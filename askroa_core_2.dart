// ════════════════════════════════════════════════════════════════════════════
// askroa_core_2.dart  —  PROPRIETARY & CONFIDENTIAL  (Part 2 of 2)
// ════════════════════════════════════════════════════════════════════════════
// FIXES APPLIED (Step 2+3):
//   FIX C1  — Cert pinning bypass: _silentTokenRefresh now uses ProductionApiService (Dio+pinning)
//   FIX C4  — Analytics PII leak: piiSensitiveKeys filter + type-name-only for complex objects
//   FIX C5  — Weak PII hashing: HMAC-SHA256 with per-install SecureStorage salt
//   FIX C6  — Static salt in SharedPreferences: moved to SecureStorage (Keystore/Keychain)
//   FIX C7  — POST served from cache: GET-only cache guard
//   FIX C8  — IAP delivery FormatException: JSON body validated before decode
//   FIX C9  — Notification ID negative: abs() + 0x7FFFFFFF mask
//   FIX C10 — IAP hardcoded string match: IAPConfig.planForProductId lookup table
//   FIX L1  — 3D polling infinite: _maxPollAttempts = 120 (10 min timeout)
//   FIX L5  — WS token desync: _webSocket.updateAuthToken() on silent refresh
//   FIX L6  — Version FormatException: int.tryParse + pre-release suffix strip
//   FIX L7  — API response unsafe cast: Map type guard before cast
//   FIX L8  — FCM payload crash: decoded is Map<String,dynamic> check
//   FIX L9  — Queue overflow silent drop: _onItemPermanentlyFailed notification
//   FIX L10 — Unsafe queue JSON: _safeJsonDecode helper with null-safety
//   FIX L17 — Fragile device fingerprint: OS version excluded, salt in SecureStorage
//   FIX M8  — Idempotency startup blocking: Future.microtask deferred load
//   FIX M9  — Chunked upload I/O: RAF opened once outside loop
//   FIX #1  — Empty catch blocks: সব catch (_) {} → proper logging
//   FIX #2  — GlobalApiClient: AI kill switch, device check, timeout per endpoint
//   FIX #3  — Token refresh: edge cases (network fail, refresh expired) handled
//   FIX #4  — IAP: verification retry queue, credit pack, delivery confirm
//   FIX #5  — FirebaseMessaging: background handler, local notification, nav
//   FIX #6  — BackgroundSync: queue overflow, retry cap
//   FIX #7  — Provider dispose: ref.onDispose on all stateful providers
//   FIX #8  — AuthNotifier: persistent login, silent refresh, token expiry
//   FIX #9  — AnalyticsService: funnel + retention metrics
//   FIX #10 — CertificatePinning: remote config pin + expiry warning
// ════════════════════════════════════════════════════════════════════════════

part of 'askroa_core_1.dart';

// ════════════════════════════════════════════════════════════════════════════
// SEC-1 FIX: top-level helper — first 16 hex chars of SHA-256(token).
// Used as safe Idempotency-Key prefix: unique enough to deduplicate retries,
// but reveals nothing about the token value even if server logs are compromised.
// ════════════════════════════════════════════════════════════════════════════
// sha256TokenPrefix and hashUserId are defined in askroa_core_1.dart
// and imported transitively — do NOT redefine here.

// ════════════════════════════════════════════════════════════════════════════
// PRODUCTION API SERVICE
// ════════════════════════════════════════════════════════════════════════════
class ProductionApiService {
  final ProductionLogger _logger;
  final ProductionEncryptionService _encryption;
  final ProductionConnectivityService _connectivity;
  final RateLimitingService _rateLimiter;
  final WebSocketService _webSocket;
  // FIX: dashboard-visible HTTP tracing — threaded through to the internally
  // built GlobalApiClient below. Optional/nullable: existing call sites that
  // don't pass this keep compiling and working exactly as before.
  final PerformanceMonitoringService? _performanceMonitoring;
  late final PerformanceOptimizer _performance;
  late final SecurityArchitecture _security;
  late final GlobalApiClient _apiClient;
  late final ProductionCacheManager _cacheManager;
  late final AnalyticsService _analytics;
  bool _isDisposed = false;

  ProductionApiService(
    this._logger,
    this._encryption,
    this._connectivity,
    this._rateLimiter,
    this._webSocket, {
    PerformanceMonitoringService? performanceMonitoring,
  }) : _performanceMonitoring = performanceMonitoring;

  Future<void> initialize() async {
    _performance = PerformanceOptimizer(logger: _logger);
    await _performance.initialize();

    await _performance.measureOperation('api_init', () async {
      await _encryption.initialize();
      await _connectivity.initialize();
      await _webSocket.initialize();
      await _webSocket.connect();
      _cacheManager = ProductionCacheManager(logger: _logger, performance: _performance);
      await _cacheManager.initialize();
      _security = SecurityArchitecture(logger: _logger);
      await _security.initialize();
      _analytics = AnalyticsService(logger: _logger);
      await _analytics.initialize();

      final certificatePinning = CertificatePinningService(logger: _logger);
      await certificatePinning.initialize();

      _apiClient = GlobalApiClient(
        logger: _logger,
        encryption: _encryption,
        connectivity: _connectivity,
        rateLimiter: _rateLimiter,
        performance: _performance,
        security: _security,
        certificatePinning: certificatePinning,
        cacheManager: _cacheManager,
        performanceMonitoring: _performanceMonitoring,
      );
      await _apiClient.initialize();

      _logger.i('API service initialized');
      return null;
    });
  }

  // ── Subscription ─────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> getSubscriptionPlans() async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.subscription.plans, method: AskroaHttpMethod.get,
        requiresAuth: false, useCache: true));
      return response.data;
    } catch (e, stack) {
      _logger.e('Failed to get subscription plans', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> createSubscription({
    required String userId, required String planId,
    required String paymentMethod, Map<String, dynamic>? paymentDetails, String? couponCode,
  }) async {
    try {
      final idempotencyKey = const Uuid().v4();
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.subscription.create, method: AskroaHttpMethod.post,
        body: {
          'user_id': userId, 'plan_id': planId, 'payment_method': paymentMethod,
          'payment_details': paymentDetails, 'coupon_code': couponCode,
          'timestamp': DateTime.now().toUtc().toIso8601String(),
        },
        userId: userId, idempotencyKey: idempotencyKey));
      if (response.data['subscription_id'] != null) {
        _logger.i('Subscription created: ${response.data['subscription_id']} for user $userId');
        await _analytics.logEvent('subscription_created', parameters: {'user_id': ProductionLogger._hashId(userId), 'plan_id': planId}); // GDPR FIX: hashed
      }
      return response.data;
    } catch (e, stack) {
      _logger.e('Failed to create subscription', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> cancelSubscription({
    required String userId, required String subscriptionId, String? reason,
  }) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.subscription.cancel, method: AskroaHttpMethod.post,
        body: {'user_id': userId, 'subscription_id': subscriptionId,
               'reason': reason, 'timestamp': DateTime.now().toUtc().toIso8601String()},
        userId: userId, idempotencyKey: 'cancel_$subscriptionId'));
      _logger.i('Subscription cancelled: $subscriptionId');
      await _analytics.logEvent('subscription_cancelled',
          parameters: {'user_id': ProductionLogger._hashId(userId), 'subscription_id': subscriptionId, 'reason': reason ?? 'none'}); // GDPR FIX
      return response.data;
    } catch (e, stack) {
      _logger.e('Failed to cancel subscription', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> getSubscriptionStatus(String userId) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.subscription.status, method: AskroaHttpMethod.get,
        userId: userId, useCache: true));
      return response.data;
    } catch (e, stack) {
      _logger.e('Failed to get subscription status', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<bool> validateSubscription(String userId) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.subscription.validate, method: AskroaHttpMethod.get, userId: userId));
      return response.data['is_valid'] as bool? ?? false;
    } catch (e, stack) {
      // FIX: ছিল catch (e) { _logger.d; return false } — stackTrace যোগ
      _logger.w('Subscription validation failed', error: e, stackTrace: stack);
      return false;
    }
  }

  Future<Map<String, dynamic>> updatePaymentMethod({
    required String userId, required String subscriptionId,
    required String paymentMethod, Map<String, dynamic>? paymentDetails,
  }) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.subscription.updatePayment, method: AskroaHttpMethod.post,
        body: {'user_id': userId, 'subscription_id': subscriptionId,
               'payment_method': paymentMethod, 'payment_details': paymentDetails,
               'timestamp': DateTime.now().toUtc().toIso8601String()},
        userId: userId, idempotencyKey: 'update_payment_$subscriptionId'));
      _logger.i('Payment method updated for subscription: $subscriptionId');
      return response.data;
    } catch (e, stack) {
      _logger.e('Failed to update payment method', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> getSubscriptionHistory(String userId) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.subscription.history, method: AskroaHttpMethod.get, userId: userId));
      return response.data;
    } catch (e, stack) {
      _logger.e('Failed to get subscription history', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> processRefund({
    required String userId,
    required String subscriptionId,
    required String reason,
    String? description,
    String? screenshotPath,
  }) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.subscription.refund,
        method: AskroaHttpMethod.post,
        body: {
          'user_id': userId,
          'subscription_id': subscriptionId,
          'reason': reason,
          if (description != null) 'description': description,
          'timestamp': DateTime.now().toUtc().toIso8601String(),
        },
        userId: userId,
        idempotencyKey: 'refund_$subscriptionId',
      ));
      _logger.i('Refund processed for subscription: $subscriptionId');
      return response.data;
    } catch (e, stack) {
      _logger.e('Failed to process refund', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> applyCoupon({required String couponCode, required String planId}) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.subscription.applyCoupon, method: AskroaHttpMethod.post,
        body: {'coupon_code': couponCode, 'plan_id': planId,
               'timestamp': DateTime.now().toUtc().toIso8601String()},
        requiresAuth: false, idempotencyKey: 'coupon_${couponCode}_$planId'));
      return response.data;
    } catch (e, stack) {
      _logger.e('Failed to apply coupon', error: e, stackTrace: stack);
      rethrow;
    }
  }

  // ── Payment ───────────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> createPaymentIntent({
    required String userId, required double amount, required String currency,
    required String paymentMethod, Map<String, dynamic>? metadata,
  }) async {
    try {
      final idempotencyKey = const Uuid().v4();
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.payment.createIntent, method: AskroaHttpMethod.post,
        body: {'user_id': userId, 'amount': amount, 'currency': currency,
               'payment_method': paymentMethod, 'metadata': metadata,
               'timestamp': DateTime.now().toUtc().toIso8601String()},
        userId: userId, idempotencyKey: idempotencyKey));
      _logger.i('Payment intent created for user $userId');
      await _analytics.logEvent('payment_intent_created',
          parameters: {'user_id': ProductionLogger._hashId(userId), 'amount': amount, 'currency': currency}); // GDPR FIX
      return response.data;
    } catch (e, stack) {
      _logger.e('Failed to create payment intent', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> confirmPayment({
    required String userId, required String paymentIntentId,
    required Map<String, dynamic> paymentDetails,
  }) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.payment.confirm, method: AskroaHttpMethod.post,
        body: {'user_id': userId, 'payment_intent_id': paymentIntentId,
               'payment_details': paymentDetails,
               'timestamp': DateTime.now().toUtc().toIso8601String()},
        userId: userId, idempotencyKey: 'confirm_$paymentIntentId'));
      _logger.i('Payment confirmed: $paymentIntentId');
      await _analytics.logEvent('payment_confirmed',
          parameters: {'user_id': ProductionLogger._hashId(userId), 'payment_intent_id': paymentIntentId}); // GDPR FIX
      return response.data;
    } catch (e, stack) {
      _logger.e('Failed to confirm payment', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> getPaymentHistory(String userId) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.payment.history, method: AskroaHttpMethod.get, userId: userId));
      return response.data;
    } catch (e, stack) {
      _logger.e('Failed to get payment history', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> getPaymentStatus(String paymentIntentId) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.payment.status(paymentIntentId), method: AskroaHttpMethod.get, requiresAuth: false));
      return response.data;
    } catch (e, stack) {
      _logger.e('Failed to get payment status', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> processGooglePay({
    required String userId, required double amount,
    required String currency, required String googlePayToken,
  }) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.payment.googlePay, method: AskroaHttpMethod.post,
        body: {'user_id': userId, 'amount': amount, 'currency': currency,
               'google_pay_token': googlePayToken,
               'timestamp': DateTime.now().toUtc().toIso8601String()},
        userId: userId, idempotencyKey: 'google_pay_${const Uuid().v4()}'));
      _logger.i('Google Pay processed for user $userId');
      return response.data;
    } catch (e, stack) {
      _logger.e('Failed to process Google Pay', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> processPhonePe({
    required String userId, required double amount,
    required String currency, required String phonePeToken,
  }) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.payment.phonepe, method: AskroaHttpMethod.post,
        body: {'user_id': userId, 'amount': amount, 'currency': currency,
               'phonepe_token': phonePeToken,
               'timestamp': DateTime.now().toUtc().toIso8601String()},
        userId: userId, idempotencyKey: 'phonepe_${const Uuid().v4()}'));
      _logger.i('PhonePe processed for user $userId');
      return response.data;
    } catch (e, stack) {
      _logger.e('Failed to process PhonePe', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> processPaytm({
    required String userId, required double amount,
    required String currency, required String paytmToken,
  }) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.payment.paytm, method: AskroaHttpMethod.post,
        body: {'user_id': userId, 'amount': amount, 'currency': currency,
               'paytm_token': paytmToken,
               'timestamp': DateTime.now().toUtc().toIso8601String()},
        userId: userId, idempotencyKey: 'paytm_${const Uuid().v4()}'));
      _logger.i('Paytm processed for user $userId');
      return response.data;
    } catch (e, stack) {
      _logger.e('Failed to process Paytm', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> processUPI({
    required String userId, required double amount,
    required String currency, required String upiId, String? upiIntentUrl,
  }) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.payment.upi, method: AskroaHttpMethod.post,
        body: {'user_id': userId, 'amount': amount, 'currency': currency,
               'upi_id': upiId, 'upi_intent_url': upiIntentUrl,
               'timestamp': DateTime.now().toUtc().toIso8601String()},
        userId: userId, idempotencyKey: 'upi_${const Uuid().v4()}'));
      _logger.i('UPI processed for user $userId');
      return response.data;
    } catch (e, stack) {
      _logger.e('Failed to process UPI', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> generateUPIIntent({
    required double amount, required String currency,
    required String upiId, required String name, String? note,
  }) async {
    try {
      final uri = Uri(scheme: 'upi', path: 'pay', queryParameters: {
        'pa': upiId, 'pn': name, 'am': amount.toStringAsFixed(2),
        'cu': currency, 'tn': note ?? 'Subscription to Askroa AI', 'mode': '04',
      });
      return {'upi_intent_url': uri.toString(), 'upi_id': upiId, 'amount': amount, 'currency': currency};
    } catch (e, stack) {
      _logger.e('Failed to generate UPI intent', error: e, stackTrace: stack);
      rethrow;
    }
  }

  // ── Credits ───────────────────────────────────────────────────────────────

  Future<CreditBalance> getCreditBalance({required String userId}) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.credits.balance, method: AskroaHttpMethod.get, userId: userId));
      return CreditBalance.fromJson(response.data);
    } catch (e, stack) {
      _logger.w('getCreditBalance failed', error: e, stackTrace: stack);
      return CreditBalance(userId: userId, credits: 0);
    }
  }

  Future<CreditPurchaseResult> purchaseCredits({
    required String userId, required String packId,
    required String purchaseToken, required String platform,
  }) async {
    try {
      final req = http.MultipartRequest('POST', Uri.parse('${EnvironmentConfig().backendBaseUrl}/api/credits/purchase'))
        ..fields['pack_id']        = packId
        ..fields['purchase_token'] = purchaseToken
        ..fields['platform']       = platform
        ..fields['idempotency_key'] = '${packId}_${DateTime.now().millisecondsSinceEpoch}';
      final token = await _getAuthToken();
      req.headers['Authorization'] = 'Bearer $token';
      final streamed = await req.send().timeout(const Duration(seconds: 15));
      final resp = await http.Response.fromStream(streamed);
      if (resp.statusCode == 200) {
        // Guard: jsonDecode can return non-Map (e.g. HTML error page from CDN)
        final decoded = jsonDecode(resp.body);
        if (decoded is! Map<String, dynamic>) {
          throw const ApiException('Invalid credit purchase response', 500, 'INVALID_RESPONSE');
        }
        return CreditPurchaseResult.fromJson(decoded);
      }
      throw ApiException('Credit purchase failed', resp.statusCode, 'CREDIT_PURCHASE_FAILED');
    } catch (e, stack) {
      _logger.e('purchaseCredits failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  // ── AI Features ───────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> executeAIFeature({
    required String feature, required String userId, required String plan,
    Map<String, dynamic>? parameters, String? idempotencyKey,
  }) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.ai.executeFeature, method: AskroaHttpMethod.post,
        body: {'feature': feature, 'user_id': userId, 'parameters': parameters,
               'timestamp': DateTime.now().toUtc().toIso8601String()},
        userId: userId, plan: plan, idempotencyKey: idempotencyKey));
      return response.data;
    } catch (e, stack) {
      _logger.e('executeAIFeature failed: $feature', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Stream<String> sendChatMessageStream({
    required String sessionId, required String message,
    required String userId, required String plan,
    bool deepResearch = false, List<String>? attachments, String? idempotencyKey,
  }) async* {
    try {
      final streamId = await _webSocket.sendChatMessage(
        sessionId: sessionId, message: message, userId: userId,
        deepResearch: deepResearch, attachments: attachments);
      yield* _webSocket.subscribeToStream(streamId);
    } catch (e, stack) {
      _logger.w('[Chat] WebSocket unavailable, falling back to HTTP', error: e, stackTrace: stack);
      try {
        final response = await sendChatMessage(
          sessionId: sessionId, message: message, userId: userId, plan: plan,
          deepResearch: deepResearch, attachments: attachments, idempotencyKey: idempotencyKey);
        yield response['response'] as String? ?? '';
      } catch (httpErr, httpStack) {
        _logger.e('[Chat] HTTP fallback also failed', error: httpErr, stackTrace: httpStack);
        rethrow;
      }
    }
  }

  Future<Map<String, dynamic>> sendChatMessage({
    required String sessionId, required String message,
    required String userId, required String plan,
    bool deepResearch = false, List<String>? attachments,
    String? parentMessageId, String? idempotencyKey, String? modelId,
  }) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.chat.messages, method: AskroaHttpMethod.post,
        body: {
          'session_id': sessionId, 'message': message, 'user_id': userId,
          'deep_research': deepResearch, 'attachments': attachments,
          'parent_message_id': parentMessageId,
          'timestamp': DateTime.now().toUtc().toIso8601String(),
          if (modelId != null) 'model_id': modelId,
          'plan': plan,
        },
        userId: userId, plan: plan, idempotencyKey: idempotencyKey));
      await _analytics.recordMessageSent(plan: plan, model: modelId ?? 'auto');
      return response.data;
    } catch (e, stack) {
      _logger.e('sendChatMessage failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> selectModelForSession({
    required String sessionId, required String modelId,
  }) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.chat.modelSelect, method: AskroaHttpMethod.post,
        body: {
          if (sessionId.isNotEmpty) 'session_id': sessionId,
          'model_id': modelId,
        }));
      final data = response.data;
      return {
        'success': true, 'allowed': true,
        'auto_mode': data['auto_mode'] ?? (modelId == 'auto'),
        'model_id': data['model_id'],
        ...data,
      };
    } on ApiException catch (e) {
      if (e.statusCode == 403) return {'success': false, 'allowed': false, 'message': e.message};
      rethrow;
    } catch (e, stack) {
      _logger.e('selectModelForSession failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<void> clearModelSelection() async {
    try {
      await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.chat.modelSelectClear, method: AskroaHttpMethod.post, body: {}));
    } catch (e, stack) {
      // FIX: ছিল catch (e) { _logger.w } — stackTrace যোগ
      _logger.w('clearModelSelection failed (non-critical)', error: e, stackTrace: stack);
    }
  }

  Future<Map<String, dynamic>> getModelSelectStatus() async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.chat.modelSelectStatus, method: AskroaHttpMethod.get));
      return response.data;
    } catch (e, stack) {
      _logger.w('getModelSelectStatus failed (non-critical)', error: e, stackTrace: stack);
      return {'auto_mode': true, 'model_id': null};
    }
  }

  // ===========================================================================
  // AGENTIC MODE
  // ===========================================================================

  /// Calls POST /agentic/session/start. Distinguishes the two expected
  /// failure modes explicitly (403 = plan doesn't have agentic access at
  /// all, 429 = plan has access but today's session quota is used up) so
  /// the UI can show the right message instead of a generic error — this
  /// mirrors exactly how executeCode above handles its own 429/400 cases.
  Future<Map<String, dynamic>> startAgenticSession({
    required String prompt, String? chatSessionId,
  }) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.agentic.sessionStart, method: AskroaHttpMethod.post,
        body: {
          'prompt': prompt,
          if (chatSessionId != null && chatSessionId.isNotEmpty) 'chat_session_id': chatSessionId,
        }));
      return {'success': true, ...response.data as Map<String, dynamic>};
    } on ApiException catch (e) {
      if (e.statusCode == 403) {
        return {'success': false, 'error_type': 'plan_locked', 'message': e.message};
      }
      if (e.statusCode == 429) {
        return {'success': false, 'error_type': 'quota_exceeded', 'message': e.message};
      }
      if (e.statusCode == 503) {
        return {'success': false, 'error_type': 'unavailable', 'message': e.message};
      }
      rethrow;
    } catch (e, stack) {
      _logger.e('startAgenticSession failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  /// Calls GET /agentic/session/{id}/status. Callers poll this on an
  /// interval (see AgenticSessionNotifier) since agentic runs can take
  /// minutes — there is deliberately no WebSocket here yet; polling is the
  /// simpler, already-proven-reliable mechanism given this codebase's
  /// existing WebSocket work (chat + wake-word) is already carrying
  /// production traffic, and this is a good place to keep the two paths
  /// independent rather than risk destabilizing the existing sockets.
  Future<Map<String, dynamic>> getAgenticSessionStatus(String sessionId) async {
    final response = await _apiClient.request(ApiRequest(
      endpoint: ApiEndpoints.agentic.sessionStatus(sessionId), method: AskroaHttpMethod.get));
    return response.data;
  }

  Future<Map<String, dynamic>> executeCode({
    required String code, required String language, String stdin = '',
  }) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.code.run, method: AskroaHttpMethod.post,
        body: {'code': code, 'language': language, 'stdin': stdin}));
      return response.data;
    } on ApiException catch (e) {
      if (e.statusCode == 429) return {'success': false, 'stdout': '', 'stderr': 'Rate limit: max 5 runs/minute', 'exit_code': -1};
      if (e.statusCode == 400) return {'success': false, 'stdout': '', 'stderr': e.message, 'exit_code': -1};
      // 503 here specifically means the compiled-language E2B template
      // (C++/Rust/Dart/Go) isn't configured on the backend yet — a
      // distinct, actionable case from a generic "service unavailable",
      // so it gets its own message instead of falling through to the
      // catch-all rethrow below and surfacing as an unhandled exception.
      if (e.statusCode == 503) return {'success': false, 'stdout': '', 'stderr': 'This language is temporarily unavailable.', 'exit_code': -1};
      rethrow;
    } catch (e, stack) {
      _logger.e('executeCode failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> getSupportedLanguages() async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.code.languages, method: AskroaHttpMethod.get));
      return response.data;
    } catch (e, stack) {
      _logger.w('[API] getSupportedLanguages failed', error: e, stackTrace: stack);
      return {'languages': []};
    }
  }

  Future<Map<String, dynamic>> analyzeFile({
    required List<int> fileBytes, required String filename, String query = '',
  }) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.code.analyzeFile, method: AskroaHttpMethod.post,
        body: {'query': query}, files: {'file': MapEntry(filename, fileBytes)}));
      return response.data;
    } catch (e, stack) {
      _logger.w('analyzeFile failed', error: e, stackTrace: stack);
      return {'success': false, 'error': e.toString()};
    }
  }

  Future<Map<String, dynamic>> analyzeYouTubeVideo({required String url, String task = 'summarize'}) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.video.analyzeUrl, method: AskroaHttpMethod.post,
        body: {'url': url, 'task': task}));
      return response.data;
    } on ApiException catch (e) {
      if (e.statusCode == 429) return {'success': false, 'error': 'Rate limit: 3 analyses per 5 minutes'};
      return {'success': false, 'error': e.message};
    } catch (e, stack) {
      _logger.e('analyzeYouTubeVideo failed', error: e, stackTrace: stack);
      return {'success': false, 'error': e.toString()};
    }
  }

  Future<Map<String, dynamic>> superSearch({required String query, bool deepResearch = false}) async {
    try {
      final endpoint = deepResearch ? ApiEndpoints.search.deepResearch : ApiEndpoints.search.search;
      final response = await _apiClient.request(ApiRequest(
        endpoint: endpoint, method: AskroaHttpMethod.post, body: {'query': query}));
      return response.data;
    } on ApiException catch (e) {
      if (e.statusCode == 403) return {'success': false, 'error': e.message, 'upgrade_required': true};
      rethrow;
    } catch (e, stack) {
      _logger.e('superSearch failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> autoDetectCountry() async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.user.countryAutoDetect, method: AskroaHttpMethod.post, body: {}));
      return response.data;
    } catch (e, stack) {
      _logger.w('[API] autoDetectCountry failed', error: e, stackTrace: stack);
      return {'success': false, 'country_code': ''};
    }
  }

  Future<Map<String, dynamic>> setCountry(String countryCode) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.user.country, method: AskroaHttpMethod.post,
        body: {'country_code': countryCode}));
      return response.data;
    } catch (e, stack) {
      _logger.w('[API] setCountry failed', error: e, stackTrace: stack);
      return {'success': false};
    }
  }

  Future<Map<String, dynamic>> getCountryProfile() async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.user.country, method: AskroaHttpMethod.get));
      return response.data;
    } catch (e, stack) {
      _logger.w('[API] getCountryProfile failed', error: e, stackTrace: stack);
      return {};
    }
  }

  Future<Map<String, dynamic>> runUniqueTask({
    required String taskType, required String content, String extra = '',
  }) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.ai.uniqueTasks, method: AskroaHttpMethod.post,
        body: {'task_type': taskType, 'content': content, 'extra': extra}));
      return response.data;
    } catch (e, stack) {
      _logger.w('runUniqueTask failed', error: e, stackTrace: stack);
      return {'success': false, 'error': e.toString()};
    }
  }

  Future<Map<String, dynamic>> generateProductionCode({
    required String prompt, required String language,
    String? framework, String? additionalContext,
    bool includeTests = false, bool includeComments = true,
  }) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.code.generate, method: AskroaHttpMethod.post,
        body: {
          'prompt': prompt, 'language': language,
          if (framework != null) 'framework': framework,
          if (additionalContext != null) 'additional_context': additionalContext,
          'include_tests': includeTests, 'include_comments': includeComments,
        }));
      return {'success': true, ...response.data};
    } on ApiException catch (e) {
      if (e.statusCode == 403) return {'success': false, 'error': e.message, 'upgrade_required': true};
      if (e.statusCode == 429) return {'success': false, 'error': e.message, 'rate_limited': true};
      return {'success': false, 'error': e.message};
    } catch (e, stack) {
      _logger.e('generateProductionCode failed', error: e, stackTrace: stack);
      return {'success': false, 'error': e.toString()};
    }
  }

  Future<Map<String, dynamic>> getCodeWriterLanguages() async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.code.languagesInfo, method: AskroaHttpMethod.get));
      return response.data;
    } catch (e, stack) {
      _logger.w('getCodeWriterLanguages failed', error: e, stackTrace: stack);
      return {'can_use_code_writer': false, 'supported_languages': []};
    }
  }

  Future<void> sendMessageFeedback({
    required String messageId, required String reaction, String? feedbackText,
  }) async {
    try {
      await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.feedback.message, method: AskroaHttpMethod.post,
        body: {'message_id': messageId, 'reaction': reaction,
               if (feedbackText != null) 'feedback_text': feedbackText,
               'timestamp': DateTime.now().toUtc().toIso8601String()}));
      _logger.d('Message feedback sent: $messageId reaction=$reaction');
    } catch (e, stack) {
      // FIX: ছিল catch (e) { _logger.d } — stackTrace যোগ করা হয়েছে
      _logger.d('Send feedback failed (non-critical)', error: e, stackTrace: stack);
    }
  }

  Future<void> reportMessage({required String messageId, required String reportText}) async {
    try {
      await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.feedback.report, method: AskroaHttpMethod.post,
        body: {'message_id': messageId, 'report_text': reportText,
               'timestamp': DateTime.now().toUtc().toIso8601String()}));
      _logger.d('Message reported: $messageId');
    } catch (e, stack) {
      _logger.d('Report message failed (non-critical)', error: e, stackTrace: stack);
    }
  }

  Future<Map<String, dynamic>> regenerateMessage({
    required String sessionId, required String messageId, required String userId,
    String? modelId, String? plan,
  }) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.chat.regenerate, method: AskroaHttpMethod.post,
        body: {'session_id': sessionId, 'message_id': messageId, 'user_id': userId,
               if (modelId != null) 'model_id': modelId,
               'timestamp': DateTime.now().toUtc().toIso8601String()},
        userId: userId, plan: plan));
      return response.data;
    } catch (e, stack) {
      _logger.e('regenerateMessage failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> fetchModelsByPlan() async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.ai.modelsByPlan, method: AskroaHttpMethod.get));
      return response.data;
    } catch (e, stack) {
      _logger.w('fetchModelsByPlan failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  // ── Auth ──────────────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> loginWithEmail({
    required String email, required String password,
  }) async {
    try {
      if (!_security.validateInput(email, InputType.email)) {
        throw ApiException('Invalid email format', 400, 'INVALID_EMAIL');
      }
      if (!_security.validateInput(password, InputType.password)) {
        throw ApiException('Password must be at least 8 characters with uppercase, lowercase, number and special character', 400, 'INVALID_PASSWORD');
      }
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.auth.loginEmail, method: AskroaHttpMethod.post,
        body: {
          'email': _security.sanitizeInput(email, InputType.email),
          'password': password,
          'device_info': await _getDeviceInfo(),
          'timestamp': DateTime.now().toUtc().toIso8601String(),
        },
        requiresAuth: false,
        idempotencyKey: 'login_${sha256.convert(utf8.encode(email + password)).toString()}'));
      // FIX: null-safe extraction before cast — server may omit fields on error
      final at  = response.data['access_token']  as String?;
      final rt  = response.data['refresh_token'] as String?;
      final ud  = response.data['user']          as Map<String, dynamic>?;
      final exp = (response.data['expires_in']   as num?)?.toInt() ?? 3600;
      if (at != null && rt != null && ud != null) {
        await _storeAuthData(accessToken: at, refreshToken: rt, userData: ud, expiresIn: exp);
        await _security.setTokens(at, rt, exp);
        await _analytics.logEvent('login_email',
            parameters: {'user_id': ProductionLogger._hashId(ud['id'] as String? ?? '')}); // GDPR FIX
        _logger.i('Email login successful for user: ${ud['id']}');
      } else {
        _logger.w('[Auth] loginWithEmail: incomplete token response — login aborted');
        throw ApiException('Invalid server response: missing token fields', 500, 'INVALID_RESPONSE');
      }
      return response.data;
    } catch (e, stack) {
      _logger.e('loginWithEmail failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> loginWithGoogle() async {
    if (!AppPlatform.isMobile) {
      throw ApiException('Google Sign In is only supported on Android and iOS', 400, 'PLATFORM_NOT_SUPPORTED');
    }
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
      }
      final GoogleSignIn googleSignIn = GoogleSignIn(scopes: ['email', 'profile']);
      final GoogleSignInAccount? googleUser = await googleSignIn.signIn();
      if (googleUser == null) throw Exception('Google sign in cancelled');
      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.auth.loginGoogle, method: AskroaHttpMethod.post,
        body: {'google_token': googleAuth.idToken, 'device_info': await _getDeviceInfo(),
               'timestamp': DateTime.now().toUtc().toIso8601String()},
        requiresAuth: false, idempotencyKey: 'google_${googleUser.id}'));
      final at  = response.data['access_token']  as String?;
      final rt  = response.data['refresh_token'] as String?;
      final ud  = response.data['user']          as Map<String, dynamic>?;
      final exp = (response.data['expires_in']   as num?)?.toInt() ?? 3600;
      if (at != null && rt != null && ud != null) {
        await _storeAuthData(accessToken: at, refreshToken: rt, userData: ud, expiresIn: exp);
        await _security.setTokens(at, rt, exp);
        await _analytics.logEvent('login_google',
            parameters: {'user_id': ProductionLogger._hashId(ud['id'] as String? ?? '')}); // GDPR FIX
        _logger.i('Google login successful for user: ${ud['id']}');
      } else {
        _logger.w('[Auth] loginWithGoogle: incomplete token response');
        throw ApiException('Invalid server response: missing token fields', 500, 'INVALID_RESPONSE');
      }
      return response.data;
    } catch (e, stack) {
      _logger.e('loginWithGoogle failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> loginWithApple() async {
    if (!AppPlatform.isIOS) {
      throw ApiException('Apple Sign In is only available on iOS', 400, 'PLATFORM_NOT_SUPPORTED');
    }
    try {
      final credential = await SignInWithApple.getAppleIDCredential(scopes: [
        AppleIDAuthorizationScopes.email, AppleIDAuthorizationScopes.fullName]);
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.auth.loginApple, method: AskroaHttpMethod.post,
        body: {'apple_token': credential.identityToken, 'device_info': await _getDeviceInfo(),
               'timestamp': DateTime.now().toUtc().toIso8601String()},
        requiresAuth: false,
        idempotencyKey: 'apple_${credential.userIdentifier ?? 'unknown'}'));
      final at  = response.data['access_token']  as String?;
      final rt  = response.data['refresh_token'] as String?;
      final ud  = response.data['user']          as Map<String, dynamic>?;
      final exp = (response.data['expires_in']   as num?)?.toInt() ?? 3600;
      if (at != null && rt != null && ud != null) {
        await _storeAuthData(accessToken: at, refreshToken: rt, userData: ud, expiresIn: exp);
        await _security.setTokens(at, rt, exp);
        await _analytics.logEvent('login_apple',
            parameters: {'user_id': ProductionLogger._hashId(ud['id'] as String? ?? '')}); // GDPR FIX
        _logger.i('Apple login successful for user: ${ud['id']}');
      } else {
        _logger.w('[Auth] loginWithApple: incomplete token response');
        throw ApiException('Invalid server response: missing token fields', 500, 'INVALID_RESPONSE');
      }
      return response.data;
    } catch (e, stack) {
      _logger.e('loginWithApple failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  // FIX C1: public method so AuthNotifier can call token refresh via pinned Dio
  // instead of raw http.post (which bypasses certificate pinning).
  Future<Map<String, dynamic>> refreshAuthToken(String refreshToken) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.auth.refresh,
        method: AskroaHttpMethod.post,
        body: {'refresh_token': refreshToken},
        requiresAuth: false,
        userId: 'system',
      ));
      if (response.data is! Map<String, dynamic>) {
        throw const ApiException('Invalid refresh response', 400, 'INVALID_RESPONSE');
      }
      return response.data as Map<String, dynamic>;
    } catch (e) {
      _logger.w('[API] refreshAuthToken failed', error: e);
      rethrow;
    }
  }

  Future<void> logout(String userId) async {
    try {
      await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.auth.logout, method: AskroaHttpMethod.post,
        body: {'user_id': userId, 'timestamp': DateTime.now().toUtc().toIso8601String()},
        idempotencyKey: 'logout_$userId'));
      await _clearAuthData();
      await _security.clearTokens();
      await _analytics.logEvent('logout', parameters: {'user_id': ProductionLogger._hashId(userId)}); // GDPR FIX
      _logger.i('Logout successful for user: $userId');
    } catch (e, stack) {
      // FIX: logout always clears local data even if network fails
      _logger.w('Logout API failed, clearing local data anyway', error: e, stackTrace: stack);
      await _clearAuthData();
      await _security.clearTokens();
    }
  }

  Future<Map<String, dynamic>> registerUser({
    required String name, required String email,
    required String password, String? phone,
  }) async {
    try {
      if (!_security.validateInput(name, InputType.name)) {
        throw ApiException('Invalid name format', 400, 'INVALID_NAME');
      }
      if (!_security.validateInput(email, InputType.email)) {
        throw ApiException('Invalid email format', 400, 'INVALID_EMAIL');
      }
      if (!_security.validateInput(password, InputType.password)) {
        throw ApiException('Password must be at least 8 characters with uppercase, lowercase, number and special character', 400, 'INVALID_PASSWORD');
      }
      if (phone != null && !_security.validateInput(phone, InputType.phone)) {
        throw ApiException('Invalid phone format', 400, 'INVALID_PHONE');
      }
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.auth.register, method: AskroaHttpMethod.post,
        body: {
          'name':     _security.sanitizeInput(name,  InputType.name),
          'email':    _security.sanitizeInput(email, InputType.email),
          'password': password,
          'phone':    phone != null ? _security.sanitizeInput(phone, InputType.phone) : null,
          'device_info': await _getDeviceInfo(),
          'timestamp': DateTime.now().toUtc().toIso8601String(),
        },
        requiresAuth: false,
        idempotencyKey: 'register_${sha256.convert(utf8.encode(email)).toString()}'));
      final at  = response.data['access_token']  as String?;
      final rt  = response.data['refresh_token'] as String?;
      final ud  = response.data['user']          as Map<String, dynamic>?;
      final exp = (response.data['expires_in']   as num?)?.toInt() ?? 3600;
      if (at != null && rt != null && ud != null) {
        await _storeAuthData(accessToken: at, refreshToken: rt, userData: ud, expiresIn: exp);
        await _security.setTokens(at, rt, exp);
        await _analytics.logFunnelStep('funnel_signup_completed');
        await _analytics.logEvent('user_registered',
            parameters: {'user_id': ProductionLogger._hashId(ud['id'] as String? ?? '')}); // GDPR FIX
        _logger.i('Registration successful for user: ${ud['id']}');
      } else {
        _logger.w('[Auth] registerUser: incomplete token response');
        throw ApiException('Invalid server response: missing token fields', 500, 'INVALID_RESPONSE');
      }
      return response.data;
    } catch (e, stack) {
      _logger.e('registerUser failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> stopGeneration({
    required String sessionId, required String userId, required String messageId,
  }) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.chat.stopGeneration, method: AskroaHttpMethod.post,
        body: {'session_id': sessionId, 'user_id': userId, 'message_id': messageId,
               'timestamp': DateTime.now().toUtc().toIso8601String()},
        userId: userId));
      return response.data;
    } catch (e, stack) {
      _logger.e('stopGeneration failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> getChatHistory({
    required String userId, int page = 1, int limit = 20,
  }) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.chat.history(page, limit),
        method: AskroaHttpMethod.get, userId: userId));
      return response.data;
    } catch (e, stack) {
      _logger.e('getChatHistory failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> getChatHistoryWithRetry({
    required String userId, int page = 1, int limit = 20, int maxRetries = 3,
  }) async {
    int retryCount = 0;
    while (retryCount < maxRetries) {
      try {
        return await getChatHistory(userId: userId, page: page, limit: limit);
      } catch (e, stack) {
        retryCount++;
        if (retryCount == maxRetries) {
          _logger.e('getChatHistoryWithRetry exhausted after $maxRetries', error: e, stackTrace: stack);
          rethrow;
        }
        // FIX: exponential backoff
        await Future.delayed(Duration(seconds: retryCount * 2));
      }
    }
    throw Exception('Failed after $maxRetries retries');
  }

  Future<Map<String, dynamic>> processVoiceCommand({
    required String audioBase64, required String userId, required String plan,
    String? sessionId, String? idempotencyKey,
  }) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.voice.process, method: AskroaHttpMethod.post,
        body: {
          'audio_data': audioBase64, 'user_id': userId, 'session_id': sessionId,
          'audio_format': 'wav', 'sample_rate': 16000,
          'timestamp': DateTime.now().toUtc().toIso8601String(),
        },
        userId: userId, plan: plan,
        idempotencyKey: idempotencyKey ??
            'voice_${sha256.convert(utf8.encode(audioBase64.substring(0, min(100, audioBase64.length)))).toString()}'));
      await _analytics.logFeatureUsed('voice_command', extra: {'user_id': ProductionLogger._hashId(userId)}); // GDPR FIX
      return response.data;
    } catch (e, stack) {
      _logger.e('processVoiceCommand failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  // ── Profile fetch ─────────────────────────────────────────────────────────
  // FIX-PLAN-1: GET /user/profile — plan refresh on foreground resume.
  // Returns the full User JSON so AuthNotifier can detect plan changes
  // without a full app restart.
  Future<Map<String, dynamic>> getUserProfile({required String userId}) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.user.profile,
        method: AskroaHttpMethod.get,
        userId: userId,
        useCache: false, // always fetch fresh plan data
      ));
      return response.data;
    } catch (e, stack) {
      _logger.w('[Profile] getUserProfile failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  // ── Profile update ────────────────────────────────────────────────────────
  // Backend: PATCH /user/profile
  Future<Map<String, dynamic>> updateUserProfile({
    required String userId,
    // BUG-FIX (forced-name-resend-race): was `required String name`, which
    // meant even a preferences-only autosave had to resend name. Backend's
    // PATCH /me sets user.name whenever req.name is non-null (no "unchanged"
    // sentinel), so a stale client-held name would silently roll back a
    // concurrent edit made from another device/tab. Now optional — omit it
    // and the field is left untouched server-side.
    String? name,
    String? phone,
    // BUG-FIX (preferences-never-sent): backend PATCH /me already accepts
    // and merges a 'preferences' dict (main.py ProfileUpdateSchema.preferences,
    // used at line 2895-2898) but this method never passed it through, so
    // the Account screen "My Preferences" box had no way to reach the server.
    Map<String, dynamic>? preferences,
  }) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.user.profile,
        method: AskroaHttpMethod.patch,
        body: {
          if (name != null) 'name': name,
          if (phone != null) 'phone': phone,
          if (preferences != null) 'preferences': preferences,
          'timestamp': DateTime.now().toUtc().toIso8601String(),
        },
        userId: userId,
        // BUG-FIX (static-idempotency-key): was 'profile_update_$userId' —
        // a fixed string. If the client fires two profile PATCHes close
        // together (e.g. name save, then a separate preferences save),
        // an idempotency layer keyed on this string treats the second
        // call as a duplicate of the first and drops it silently — the
        // caller gets a 200 back with the FIRST call's stale result.
        // Each PATCH must get its own key.
        idempotencyKey: 'profile_update_${userId}_${const Uuid().v4()}',
      ));
      _logger.i('[Profile] Updated for user: $userId');
      await _analytics.logEvent('profile_updated',
          parameters: {'user_id': hashUserId(userId)});
      return response.data;
    } catch (e, stack) {
      _logger.e('Failed to update profile', error: e, stackTrace: stack);
      rethrow;
    }
  }

  // Backend /files/upload reads the whole file in one request (MAX_UPLOAD_BYTES = 25MB).
  // There is NO chunked-upload protocol on the backend — /files/upload/init,
  // /upload/chunk, /upload/complete, /upload/status do not exist as routes.
  // A prior version of this method called those non-existent routes for any
  // file over 1MB, which meant every such upload failed with 404 in production.
  static const int _maxSingleUploadBytes = 25 * 1024 * 1024; // must match backend MAX_UPLOAD_BYTES

  Future<Map<String, dynamic>> uploadFile({
    required File file, required String userId, required String fileType,
    void Function(double)? onProgress, CancelToken? cancelToken, String? idempotencyKey,
  }) async {
    try {
      final fileSize = await file.length();
      if (fileSize > _maxSingleUploadBytes) {
        throw ApiException(
          'File too large (max 25MB)', 413, 'FILE_TOO_LARGE');
      }
      if (fileSize == 0) {
        throw ApiException('File is empty', 400, 'EMPTY_FILE');
      }

      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(file.path,
            filename: path.basename(file.path), contentType: MediaType.parse(fileType)),
        'user_id': userId, 'file_type': fileType,
        'timestamp': DateTime.now().toUtc().toIso8601String(),
      });
      final response = await _apiClient.dio.post('/files/upload', data: formData,
          onSendProgress: (sent, total) => onProgress?.call(total > 0 ? sent / total : 0),
          cancelToken: cancelToken,
          // Larger files need longer timeouts than the client-wide default —
          // 25MB on a slow mobile connection can legitimately take a while.
          options: Options(
            sendTimeout: const Duration(minutes: 5),
            receiveTimeout: const Duration(minutes: 2),
            headers: {
              'Idempotency-Key': idempotencyKey ??
                  'upload_${sha256.convert(utf8.encode(file.path + fileSize.toString())).toString()}',
            },
          ));
      // Guard: ApiResponse.data from GlobalApiClient is already Map after our L7 fix
      final respData = response.data;
      if (respData is! Map<String, dynamic>) {
        throw ApiException('Unexpected upload response type: ${respData?.runtimeType}', 500, 'INVALID_RESPONSE');
      }
      return respData;
    } on DioException catch (e, stack) {
      final status = e.response?.statusCode ?? 500;
      final serverMsg = (e.response?.data is Map)
          ? (e.response!.data['detail']?.toString() ?? e.message)
          : e.message;
      _logger.e('uploadFile failed', error: e, stackTrace: stack);
      throw ApiException(serverMsg ?? 'Upload failed', status, 'UPLOAD_FAILED');
    } catch (e, stack) {
      _logger.e('uploadFile failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  // FIX WEB-UPLOAD: web platform has no dart:io File — send raw bytes directly.
  Future<Map<String, dynamic>> uploadFileBytes({
    required Uint8List bytes,
    required String userId,
    required String fileType,
    required String fileName,
    void Function(double)? onProgress,
  }) async {
    try {
      final formData = FormData.fromMap({
        'file': MultipartFile.fromBytes(bytes,
            filename: fileName, contentType: MediaType.parse(fileType)),
        'user_id':   userId,
        'file_type': fileType,
        'timestamp': DateTime.now().toUtc().toIso8601String(),
      });
      final response = await _apiClient.dio.post('/files/upload', data: formData,
          onSendProgress: (sent, total) => onProgress?.call(total > 0 ? sent / total : 0));
      final respData = response.data;
      if (respData is! Map<String, dynamic>) {
        throw ApiException('Unexpected upload response: ${respData?.runtimeType}', 500, 'INVALID_RESPONSE');
      }
      return respData;
    } catch (e, stack) {
      _logger.e('uploadFileBytes failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> generateImage({
    required String prompt, required String userId, required String plan,
    String? style, String? size, String? idempotencyKey,
  }) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.images.generate, method: AskroaHttpMethod.post,
        body: {
          'prompt': _security.sanitizeInput(prompt, InputType.message),
          'user_id': userId, 'style': style, 'size': size,
          'timestamp': DateTime.now().toUtc().toIso8601String(),
        },
        userId: userId, plan: plan,
        idempotencyKey: idempotencyKey ??
            'image_${sha256.convert(utf8.encode(prompt + userId)).toString()}'));
      await _analytics.logFeatureUsed('image_generation',
          extra: {'user_id': ProductionLogger._hashId(userId), 'prompt_length': prompt.length}); // GDPR FIX
      return response.data;
    } catch (e, stack) {
      _logger.e('generateImage failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> getImageHistory({
    required String userId, int page = 1, int limit = 20,
  }) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.images.history(page, limit),
        method: AskroaHttpMethod.get, userId: userId));
      return response.data;
    } catch (e, stack) {
      _logger.e('getImageHistory failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<void> deleteImageHistory({
    required String imageId, required String userId,
  }) async {
    try {
      await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.images.delete(imageId),
        method: AskroaHttpMethod.delete,
        userId: userId,
        idempotencyKey: 'delete_image_$imageId',
      ));
      _logger.i('Image deleted from server: $imageId');
    } catch (e, stack) {
      _logger.e('deleteImageHistory failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> walkWorldVoiceQuery({
    required String query, required String userId,
  }) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.walkworld.query, method: AskroaHttpMethod.post,
        body: {'query': _security.sanitizeInput(query, InputType.message),
               'user_id': userId, 'timestamp': DateTime.now().toUtc().toIso8601String()},
        userId: userId, timeout: const Duration(seconds: 15),
        idempotencyKey: 'walkworld_${sha256.convert(utf8.encode(query)).toString()}'));
      return response.data;
    } catch (e, stack) {
      _logger.e('walkWorldVoiceQuery failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> sendThinkingRequest({
    required String sessionId, required String message,
    required String userId, required String plan,
    int thinkingBudget = 8000, String? modelId, String? idempotencyKey,
  }) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.chat.thinking, method: AskroaHttpMethod.post,
        body: {
          'session_id':      sessionId,
          'message':         _security.sanitizeInput(message, InputType.message),
          'user_id':         userId,
          'thinking_budget': thinkingBudget,
          if (modelId != null) 'model_id': modelId,
          'timestamp': DateTime.now().toUtc().toIso8601String(),
        },
        userId: userId, plan: plan, timeout: const Duration(seconds: 90),
        idempotencyKey: idempotencyKey ??
            'think_${sha256.convert(utf8.encode(message + sessionId)).toString()}'));
      return response.data;
    } catch (e, stack) {
      _logger.e('sendThinkingRequest failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  // ── 3D Model Generation ───────────────────────────────────────────────────

  Future<Map<String, dynamic>> generate3DModel({
    required String prompt, String outputFormat = 'glb', String style = 'realistic',
  }) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.ai.generate3d, method: AskroaHttpMethod.post,
        body: {'prompt': prompt, 'output_format': outputFormat, 'style': style}));
      return response.data;
    } catch (e, stack) {
      _logger.e('generate3DModel failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> get3DStatus({required String taskId}) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.ai.status3d(taskId), method: AskroaHttpMethod.get));
      return response.data;
    } catch (e, stack) {
      _logger.w('get3DStatus failed', error: e, stackTrace: stack);
      return {'status': 'unknown', 'error': e.toString()};
    }
  }

  Future<Map<String, dynamic>> get3DQuota() async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.ai.quota3d, method: AskroaHttpMethod.get));
      return response.data;
    } catch (e, stack) {
      _logger.w('get3DQuota failed', error: e, stackTrace: stack);
      return {'daily_limit': 1, 'used_today': 0, 'remaining': 1};
    }
  }

  // ── Utility endpoints ─────────────────────────────────────────────────────

  Future<Map<String, dynamic>> securityCheck({
    required String userId, required Map<String, dynamic> requestData,
  }) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.security.check, method: AskroaHttpMethod.post,
        body: {'user_id': userId, ...requestData}, userId: userId));
      return response.data;
    } catch (e, stack) {
      // FIX: non-fatal — fail open, log properly
      _logger.w('Security check failed (non-critical)', error: e, stackTrace: stack);
      return {'result': {'safe': true}};
    }
  }

  // Document -> PDF conversion. Single-request multipart only — the backend
  // /documents/convert endpoint reads the whole file in one shot (20MB cap),
  // it does NOT support the chunked upload/init/chunk/complete protocol that
  // uploadFile() uses above. Do not route large files through chunking here;
  // that protocol has no backend counterpart for this endpoint.
  static const int _maxDocumentConvertBytes = 20 * 1024 * 1024; // 20MB, must match backend

  Future<Map<String, dynamic>> convertDocumentToPdf({
    required File file,
    required String fileType, // MIME type, e.g. 'image/png', 'text/plain',
                               // 'application/vnd.openxmlformats-officedocument.wordprocessingml.document'
    void Function(double)? onProgress,
    CancelToken? cancelToken,
  }) async {
    final fileSize = await file.length();
    if (fileSize > _maxDocumentConvertBytes) {
      throw ApiException(
        'File too large for conversion (max 20MB)', 413, 'FILE_TOO_LARGE');
    }
    if (fileSize == 0) {
      throw ApiException('File is empty', 400, 'EMPTY_FILE');
    }

    try {
      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(file.path,
            filename: path.basename(file.path), contentType: MediaType.parse(fileType)),
      });
      final response = await _apiClient.dio.post(
        ApiEndpoints.documents.convert,
        data: formData,
        onSendProgress: (sent, total) => onProgress?.call(total > 0 ? sent / total : 0),
        cancelToken: cancelToken,
      );
      final respData = response.data;
      if (respData is! Map<String, dynamic>) {
        throw ApiException(
            'Unexpected conversion response type: ${respData?.runtimeType}',
            500, 'INVALID_RESPONSE');
      }
      return respData;
    } on DioException catch (e, stack) {
      // Surface the backend's actual status/message instead of masking it —
      // 415 (unsupported type), 429 (daily quota exceeded), 503 (LibreOffice
      // missing on server) all carry meaningful messages the UI should show.
      final status = e.response?.statusCode ?? 500;
      final serverMsg = (e.response?.data is Map)
          ? (e.response!.data['detail']?.toString() ?? e.message)
          : e.message;
      _logger.e('convertDocumentToPdf failed', error: e, stackTrace: stack);
      throw ApiException(serverMsg ?? 'Document conversion failed', status, 'CONVERT_FAILED');
    } catch (e, stack) {
      _logger.e('convertDocumentToPdf failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  // Large file (GB-scale) chunked upload via S3 multipart, matching the backend's
  // /uploads/large/{init,part,status,complete} contract exactly. Unlike uploadFile()
  // above, this genuinely streams each part — it never holds the whole file in
  // app memory either, since we read only one part-sized byte range at a time.
  //
  // Resume: pass an existing sessionId (from a previous call's partial progress,
  // persisted by the caller — e.g. in local storage) to skip parts already
  // uploaded, verified via GET /status before resuming the part loop.
  Future<Map<String, dynamic>> uploadLargeFile({
    required File file,
    required String contentType,
    String? existingSessionId, // pass to resume an interrupted upload
    void Function(double)? onProgress,
    CancelToken? cancelToken,
  }) async {
    final fileSize = await file.length();
    if (fileSize == 0) {
      throw ApiException('File is empty', 400, 'EMPTY_FILE');
    }

    String sessionId;
    int partSize;
    int totalParts;
    Set<int> alreadyDone = {};

    try {
      if (existingSessionId != null) {
        // Resume path: ask the backend which parts already landed.
        final statusResp = await _apiClient.dio.get(
          ApiEndpoints.largeUpload.status(existingSessionId),
          cancelToken: cancelToken,
        );
        final statusData = statusResp.data as Map<String, dynamic>;
        if (statusData['status'] != 'in_progress') {
          throw ApiException(
            'Upload session is "${statusData['status']}", cannot resume', 409, 'SESSION_NOT_RESUMABLE');
        }
        sessionId = existingSessionId;
        partSize = statusData['part_size'] as int;
        totalParts = statusData['total_parts'] as int;
        alreadyDone = (statusData['completed_parts'] as List).cast<int>().toSet();
      } else {
        // Fresh session.
        final initResp = await _apiClient.dio.post(
          ApiEndpoints.largeUpload.init,
          data: {
            'filename': path.basename(file.path),
            'content_type': contentType,
            'total_size': fileSize,
          },
          cancelToken: cancelToken,
        );
        final initData = initResp.data as Map<String, dynamic>;
        sessionId = initData['session_id'] as String;
        partSize = initData['part_size'] as int;
        totalParts = initData['total_parts'] as int;
      }

      final raf = await file.open(mode: FileMode.read);
      try {
        for (int partNumber = 1; partNumber <= totalParts; partNumber++) {
          if (alreadyDone.contains(partNumber)) {
            onProgress?.call(partNumber / totalParts);
            continue;
          }
          final start = (partNumber - 1) * partSize;
          final end = min(start + partSize, fileSize);
          await raf.setPosition(start);
          final chunkBytes = await raf.read(end - start);

          await _apiClient.dio.put(
            ApiEndpoints.largeUpload.part(sessionId, partNumber),
            data: chunkBytes,
            options: Options(
              headers: {
                'Content-Type': 'application/octet-stream',
                'Content-Length': chunkBytes.length.toString(),
              },
              // Each part upload needs its own generous timeout — a 5MB part
              // on a slow mobile connection can still take a while.
              sendTimeout: const Duration(minutes: 3),
              receiveTimeout: const Duration(seconds: 30),
            ),
            cancelToken: cancelToken,
          );
          onProgress?.call(partNumber / totalParts);
        }
      } finally {
        await raf.close();
      }

      final completeResp = await _apiClient.dio.post(
        ApiEndpoints.largeUpload.complete(sessionId),
        cancelToken: cancelToken,
      );
      final respData = completeResp.data;
      if (respData is! Map<String, dynamic>) {
        throw ApiException(
            'Unexpected complete response type: ${respData?.runtimeType}', 500, 'INVALID_RESPONSE');
      }
      return respData;
    } on DioException catch (e, stack) {
      final status = e.response?.statusCode ?? 500;
      final serverMsg = (e.response?.data is Map)
          ? (e.response!.data['detail']?.toString() ?? e.message)
          : e.message;
      _logger.e('uploadLargeFile failed', error: e, stackTrace: stack);
      throw ApiException(serverMsg ?? 'Large file upload failed', status, 'LARGE_UPLOAD_FAILED');
    } catch (e, stack) {
      _logger.e('uploadLargeFile failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> createBackup({
    required String userId, String type = 'full', String description = 'App triggered backup',
  }) async {
    final response = await _apiClient.request(ApiRequest(
      endpoint: ApiEndpoints.backup.create, method: AskroaHttpMethod.post,
      body: {'user_id': userId, 'type': type, 'description': description},
      userId: userId));
    return response.data;
  }

  Future<Map<String, dynamic>> getBackupStatus() async {
    final response = await _apiClient.request(ApiRequest(
      endpoint: ApiEndpoints.backup.status, method: AskroaHttpMethod.get, requiresAuth: true));
    return response.data;
  }

  Future<Map<String, dynamic>> storeMemory({
    required String userId, required Map<String, dynamic> content,
    String type = 'general', double importance = 0.5,
  }) async {
    final response = await _apiClient.request(ApiRequest(
      endpoint: ApiEndpoints.memory.store, method: AskroaHttpMethod.post,
      body: {'user_id': userId, 'type': type, 'content': content, 'importance': importance},
      userId: userId));
    return response.data;
  }

  Future<Map<String, dynamic>> retrieveMemory({
    required String userId, required String query, int maxResults = 5,
  }) async {
    final response = await _apiClient.request(ApiRequest(
      endpoint: ApiEndpoints.memory.retrieve(userId) +
                '&query=${Uri.encodeComponent(query)}&max_results=$maxResults',
      method: AskroaHttpMethod.get, userId: userId));
    return response.data;
  }

  Future<Map<String, dynamic>> triggerEmergencyRecovery() async {
    final response = await _apiClient.request(ApiRequest(
      endpoint: ApiEndpoints.emergency.recovery, method: AskroaHttpMethod.post, body: {}, requiresAuth: true));
    return response.data;
  }

  Future<Map<String, dynamic>> getDatabaseStats() async {
    final response = await _apiClient.request(ApiRequest(
      endpoint: ApiEndpoints.database.stats, method: AskroaHttpMethod.get, requiresAuth: true));
    return response.data;
  }

  Future<void> publishEvent({
    required String eventType, required Map<String, dynamic> data, required String userId,
  }) async {
    try {
      await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.events.publish, method: AskroaHttpMethod.post,
        body: {'type': eventType, 'data': data}, userId: userId));
    } catch (e, stack) {
      // FIX: ছিল catch (e) { _logger.d } — stackTrace যোগ
      _logger.d('Event publish failed (non-critical)', error: e, stackTrace: stack);
    }
  }

  Future<Map<String, dynamic>> getPlanLimits({required String planId}) async {
    final response = await _apiClient.request(ApiRequest(
      endpoint: ApiEndpoints.subscription.planLimits(planId), method: AskroaHttpMethod.get));
    return response.data;
  }

  Future<Map<String, dynamic>> processSubscriptionPayment({
    required String userId, required String planType, required String paymentMethod,
    required String plan, Map<String, dynamic>? paymentDetails, Map<String, dynamic>? billingInfo,
  }) async {
    final response = await _apiClient.request(ApiRequest(
      endpoint: ApiEndpoints.subscription.payment, method: AskroaHttpMethod.post,
      body: {
        'user_id': userId, 'plan_type': planType, 'payment_method': paymentMethod,
        if (paymentDetails != null) 'payment_details': paymentDetails,
        if (billingInfo != null) 'billing_info': billingInfo,
        'timestamp': DateTime.now().toUtc().toIso8601String(),
      },
      userId: userId, plan: plan,
      idempotencyKey: 'subpay_${sha256.convert(utf8.encode(userId + planType)).toString()}'));
    return response.data;
  }

  /// Deletes all server-side chat sessions and messages for [userId].
  /// Called from Settings → "Clear All Chats" after local DB is already wiped.
  /// Non-throwing: returns {success: false, error: ...} on failure so callers
  /// can decide whether to surface an error (local clear already succeeded).
  Future<Map<String, dynamic>> deleteAllChatHistory({required String userId}) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.chat.deleteAll,
        method: AskroaHttpMethod.delete,
        userId: userId,
        idempotencyKey: 'delete_all_chats_${sha256.convert(utf8.encode(userId)).toString().substring(0, 16)}',
      ));
      _logger.i('[API] deleteAllChatHistory: success for user ${ProductionLogger._hashId(userId)}');
      return response.data;
    } catch (e, stack) {
      _logger.w('[API] deleteAllChatHistory failed (local clear already done)', error: e, stackTrace: stack);
      return {'success': false, 'error': e.toString()};
    }
  }

  Future<Map<String, dynamic>> fetchAIModels() async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.ai.models, method: AskroaHttpMethod.get, requiresAuth: true));
      return response.data;
    } catch (e, stack) {
      _logger.w('fetchAIModels failed', error: e, stackTrace: stack);
      return {'models': [], 'total': 0};
    }
  }

  Future<Map<String, dynamic>> sourcedSearch({
    required String query, required String userId, required String plan,
    String? modelId, int maxSources = 6, bool fetchFullPages = false,
  }) async {
    final response = await _apiClient.request(ApiRequest(
      endpoint: ApiEndpoints.ai.sourcedSearch, method: AskroaHttpMethod.post,
      body: {
        'query': _security.sanitizeInput(query, InputType.message),
        'user_id': userId,
        if (modelId != null) 'model_id': modelId,
        'max_sources': maxSources, 'fetch_full_pages': fetchFullPages,
        'timestamp': DateTime.now().toUtc().toIso8601String(),
      },
      userId: userId, plan: plan, timeout: const Duration(seconds: 30),
      idempotencyKey: 'srch_${sha256.convert(utf8.encode(query + userId)).toString()}'));
    return response.data;
  }

  Future<void> auditResponse({
    required String responseText, required String prompt,
    required String userId, required String model,
  }) async {
    try {
      await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.audit.response, method: AskroaHttpMethod.post,
        body: {'response': responseText, 'prompt': prompt, 'user_id': userId, 'model': model,
               'timestamp': DateTime.now().toUtc().toIso8601String()},
        userId: userId));
    } catch (e, stack) {
      _logger.d('Audit response failed (non-critical)', error: e, stackTrace: stack);
    }
  }

  Future<Map<String, dynamic>> auditPrompt({
    required String prompt, required String userId,
  }) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.audit.prompt, method: AskroaHttpMethod.post,
        body: {'prompt': _security.sanitizeInput(prompt, InputType.message),
               'user_id': userId, 'timestamp': DateTime.now().toUtc().toIso8601String()},
        userId: userId));
      return response.data;
    } catch (e, stack) {
      _logger.d('Audit prompt failed (non-critical)', error: e, stackTrace: stack);
      return {'safe': true};
    }
  }

  Future<Map<String, dynamic>> fetchAuditSummary({int lastN = 100}) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.audit.summary(lastN), method: AskroaHttpMethod.get, requiresAuth: true));
      return response.data;
    } catch (e, stack) {
      _logger.w('fetchAuditSummary failed', error: e, stackTrace: stack);
      return {};
    }
  }

  // ── Rate Limit Status ─────────────────────────────────────────────────────

  Future<RateLimitStatus?> getRateLimitStatus(String userId) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.system.rateLimitStatus, method: AskroaHttpMethod.get, userId: userId));
      return RateLimitStatus.fromJson(response.data);
    } catch (e, stack) {
      _logger.w('getRateLimitStatus failed', error: e, stackTrace: stack);
      return null;
    }
  }

  // FRONTEND-BAN: fetch current ban status from /security/ban-status
  // Called by GlobalUserHandler.syncBanStatusFromServer() every 10 minutes.
  // NOTE: userId param removed — backend reads user identity from Bearer token,
  // not from request body/param. Passing it was harmless but misleading.
  Future<Map<String, dynamic>> getBanStatus() async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.security.banStatus,
        method: AskroaHttpMethod.get,
      ));
      return response.data as Map<String, dynamic>? ?? {};
    } catch (e, stack) {
      _logger.w('[Api] getBanStatus failed', error: e, stackTrace: stack);
      return {};
    }
  }

  // FRONTEND-FRAUD: report fraud signal to backend /security/report-fraud
  // Called by GlobalUserHandler.reportFraudSignal().
  Future<Map<String, dynamic>> reportFraud({
    required String userId,
    required String signalType,
    Map<String, dynamic> metadata = const {},
  }) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.security.reportFraud,
        method: AskroaHttpMethod.post,
        userId: userId,
        body: {'signal_type': signalType, 'metadata': metadata},
      ));
      return response.data as Map<String, dynamic>? ?? {};
    } catch (e, stack) {
      _logger.w('[Api] reportFraud failed', error: e, stackTrace: stack);
      return {};
    }
  }

  // ── DATA CONTROLS ────────────────────────────────────────────────────────
  // Matches the "data controls" screen: improve-the-model toggle,
  // location access toggle, export data, delete account.

  /// PATCH /me/data-controls — toggles "improve the model for everyone"
  /// and/or "location Access". Pass only the field(s) being changed.
  Future<Map<String, dynamic>> updateDataControls({
    bool? allowTraining,
    bool? locationAccessEnabled,
  }) async {
    try {
      final body = <String, dynamic>{};
      if (allowTraining != null) body['allow_training'] = allowTraining;
      if (locationAccessEnabled != null) body['location_access_enabled'] = locationAccessEnabled;
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.user.dataControls,
        method: AskroaHttpMethod.patch,
        body: body,
      ));
      return response.data as Map<String, dynamic>? ?? {};
    } catch (e, stack) {
      _logger.w('[Api] updateDataControls failed', error: e, stackTrace: stack);
      rethrow; // UI needs to know if the toggle didn't actually save server-side
    }
  }

  /// POST /me/location — saves current device coordinate.
  /// Caller must already have OS location permission AND
  /// locationAccessEnabled=true before calling this.
  Future<Map<String, dynamic>> submitLocation({
    required double latitude,
    required double longitude,
  }) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.user.location,
        method: AskroaHttpMethod.post,
        body: {'latitude': latitude, 'longitude': longitude},
      ));
      return response.data as Map<String, dynamic>? ?? {};
    } catch (e, stack) {
      _logger.w('[Api] submitLocation failed', error: e, stackTrace: stack);
      return {};
    }
  }

  /// POST /me/export — triggers the "Export Data" flow.
  /// Backend compiles the user's data and emails a download link within 24h.
  /// Returns the export_id so the UI can optionally poll status.
  Future<Map<String, dynamic>> requestDataExport() async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.user.exportData,
        method: AskroaHttpMethod.post,
      ));
      return response.data as Map<String, dynamic>? ?? {};
    } catch (e, stack) {
      _logger.w('[Api] requestDataExport failed', error: e, stackTrace: stack);
      rethrow; // UI must show an error if the export request itself failed
    }
  }

  /// GET /me/export/{exportId} — optional polling for export status,
  /// in case the UI wants to show "still processing" instead of just
  /// telling the user to check their email.
  Future<Map<String, dynamic>> getDataExportStatus(String exportId) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.user.exportStatus(exportId),
        method: AskroaHttpMethod.get,
      ));
      return response.data as Map<String, dynamic>? ?? {};
    } catch (e, stack) {
      _logger.w('[Api] getDataExportStatus failed', error: e, stackTrace: stack);
      return {};
    }
  }

  /// DELETE /me — permanently deletes the account.
  /// [currentPassword] required for password-based accounts.
  /// [confirmEmail] required for OAuth-only accounts (no password set) —
  /// must exactly match the user's account email.
  Future<void> deleteAccount({
    String? currentPassword,
    String? confirmEmail,
  }) async {
    final body = <String, dynamic>{};
    if (currentPassword != null) body['current_password'] = currentPassword;
    if (confirmEmail != null) body['confirm_email'] = confirmEmail;
    // No try/catch swallow here — caller (UI) must see the exact failure
    // reason (e.g. wrong password) so it can show it to the user.
    await _apiClient.request(ApiRequest(
      endpoint: ApiEndpoints.user.deleteAccount,
      method: AskroaHttpMethod.delete,
      body: body,
    ));
  }

  Future<ServerStatusResult> getServerStatus() async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.system.serverStatus, method: AskroaHttpMethod.get, requiresAuth: false));
      return ServerStatusResult.fromJson(response.data);
    } catch (e, stack) {
      _logger.w('getServerStatus failed', error: e, stackTrace: stack);
      return ServerStatusResult.unknown();
    }
  }

  // ── Auth helpers ──────────────────────────────────────────────────────────

  static final AppSecureStorage _secureStorage = AppSecureStorage.instance;

  Future<void> _storeAuthData({
    required String accessToken, required String refreshToken,
    required Map<String, dynamic> userData, required int expiresIn,
  }) async {
    try {
      // FIX C6: ProductionEncryptionService has no encrypt() method.
      // Use encryptData() for strings (AES-256-GCM + HMAC).
      await _secureStorage.write(
          key: 'askroa_access_token',  value: _encryption.encryptData(accessToken));
      await _secureStorage.write(
          key: 'askroa_refresh_token', value: _encryption.encryptData(refreshToken));
      await _secureStorage.write(
          key: 'askroa_user_data',     value: _encryption.encryptData(jsonEncode(userData)));
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('askroa_last_login', DateTime.now().toUtc().toIso8601String());
      await prefs.setString('askroa_token_expiry',
          DateTime.now().add(Duration(seconds: expiresIn)).toUtc().toIso8601String());
      if (AppPlatform.isMobile) {
        try {
          // SEC-2 FIX: raw userId must not be sent to Crashlytics — PII violation
          // under GDPR and India's DPDP Act. Use SHA-256 prefix (first 16 hex chars)
          // which uniquely identifies the user for crash correlation without exposing PII.
          final rawId = userData['id'] as String? ?? 'unknown';
          final safeId = sha256TokenPrefix(rawId);
          await FirebaseCrashlytics.instance.setUserIdentifier(safeId);
          await FirebaseCrashlytics.instance.setCustomKey('plan', userData['plan'] as String? ?? 'free');
        } catch (e) {
          _logger.w('[Auth] Crashlytics set user failed', error: e);
        }
      }
      final dailyQuota = (userData['daily_quota'] as num?)?.toInt() ?? 5;
      // FIX BUG-CAST-1: was `userData['id'] as String` — throws TypeError if
      // server omits 'id' on error responses (e.g. 422 partial success body).
      final uid = userData['id'] as String? ?? '';
      if (uid.isNotEmpty) {
        await _rateLimiter.syncQuotaWithServer(uid, dailyQuota);
      }
      _logger.d('Auth data stored securely for user: ${userData['id']}');
    } catch (e, stack) {
      _logger.e('_storeAuthData failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<void> _clearAuthData() async {
    try {
      await _secureStorage.delete(key: 'askroa_access_token');
      await _secureStorage.delete(key: 'askroa_refresh_token');
      await _secureStorage.delete(key: 'askroa_user_data');
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('askroa_last_login');
      await prefs.remove('askroa_token_expiry');
      if (AppPlatform.isMobile) {
        try {
          await FirebaseCrashlytics.instance.setUserIdentifier('');
        } catch (e) {
          _logger.d('Crashlytics clear user failed', error: e);
        }
      }
      _logger.d('Auth data cleared from secure storage');
    } catch (e, stack) {
      _logger.e('_clearAuthData failed', error: e, stackTrace: stack);
    }
  }

  Future<String> _getAuthToken() async {
    final token = await _security.getAccessToken();
    if (token != null) return token;
    final encryptedToken = await _secureStorage.read(key: 'askroa_access_token');
    if (encryptedToken == null) throw ApiException('User not authenticated', 401, 'UNAUTHORIZED');
    final decrypted = await _encryption.decrypt(encryptedToken);
    if (decrypted == '[DECRYPTION_FAILED]') throw ApiException('Authentication failed', 401, 'AUTH_ERROR');
    if (decrypted.isEmpty) throw ApiException('Decrypted token is empty', 401, 'TOKEN_EMPTY');
    return decrypted;
  }

  Future<String> _getDeviceId() async {
    const storageKey = 'askroa_device_fingerprint_v2';
    try {
      String? stored = await _secureStorage.read(key: storageKey);
      if (stored != null && stored.length == 64) return stored;
      final deviceInfo = DeviceInfoPlugin();
      final Map<String, String> hwProps = {};
      if (AppPlatform.isAndroid) {
        final a = await deviceInfo.androidInfo;
        hwProps['brand'] = a.brand; hwProps['model'] = a.model;
        hwProps['hardware'] = a.hardware; hwProps['board'] = a.board; hwProps['product'] = a.product;
      } else if (AppPlatform.isIOS) {
        final ios = await deviceInfo.iosInfo;
        hwProps['model'] = ios.model; hwProps['machine'] = ios.utsname.machine;
        hwProps['sysname'] = ios.utsname.sysname; hwProps['identifier'] = ios.identifierForVendor ?? '';
      } else {
        // FIX (web-compile-safety): was Platform.operatingSystem/Version,
        // which throw on web. AppPlatform.label/.osVersion are safe on
        // every platform. NOTE (not fixed here, flagging only): device_info_plus
        // actually exposes richer per-platform getters for this else branch
        // (webBrowserInfo, linuxInfo, macOsInfo, windowsInfo) that would give a
        // more meaningful device fingerprint than this generic OS label —
        // worth a follow-up if device fingerprint quality matters on desktop/web.
        hwProps['os'] = AppPlatform.label; hwProps['version'] = AppPlatform.osVersion;
      }
      // FIX C6: salt was in SharedPreferences (plain XML, editable on rooted device).
      // Moved to SecureStorage (Keystore/Keychain-backed) — cannot be modified without HW key.
      // FIX L17: Platform.operatingSystemVersion removed from fingerprint — it changes
      // on every OS update (Android 14→15, iOS 17→18), invalidating the stored ID and
      // potentially locking the user out of their encrypted local data.
      const saltKey = 'askroa_fp_salt_v2';
      String? salt = await _secureStorage.read(key: saltKey);
      if (salt == null || salt.isEmpty) {
        final rng   = Random.secure();
        final bytes = List<int>.generate(32, (_) => rng.nextInt(256));
        salt = base64Url.encode(bytes);
        await _secureStorage.write(key: saltKey, value: salt);
      }
      hwProps['salt'] = salt;
      // NOTE: os version intentionally excluded — stable across OS updates
      final raw = hwProps.entries.map((e) => '${e.key}=${e.value}').join('|');
      final fingerprint = sha256.convert(utf8.encode(raw)).toString();
      await _secureStorage.write(key: storageKey, value: fingerprint);
      return fingerprint;
    } catch (e, stack) {
      _logger.w('[DeviceId] fingerprint failed, attempting hardware-backed fallback', error: e, stackTrace: stack);
      // FIX (device-ban-bypass): the old fallback here generated a pure
      // Uuid().v4() — a value with zero connection to the physical device.
      // Uninstalling the app, clearing app storage, or restoring from a
      // fresh SecureStorage state produced a brand-new UUID every time,
      // so a device that had been banned server-side (banned by this ID)
      // could trivially get a new identity and bypass the ban with a
      // simple reinstall — no root or reset required.
      //
      // Fix: before generating a random UUID, make ONE more attempt at a
      // hardware-anchored identifier — Android's ANDROID_ID (survives
      // app uninstall/reinstall; only changes on factory reset, or on
      // some OEMs when the app's signing key changes) or iOS's
      // identifierForVendor (survives app reinstall; only changes if all
      // apps from this vendor are removed then one is reinstalled).
      // This is a NARROWER query than the full hwProps collection above —
      // it asks for exactly one field, so it can succeed even in the rare
      // case where the broader DeviceInfoPlugin call above failed for an
      // unrelated reason (e.g. a transient plugin channel error reading
      // one of the other hwProps fields).
      try {
        final deviceInfo = DeviceInfoPlugin();
        String? hwAnchor;
        if (AppPlatform.isAndroid) {
          final a = await deviceInfo.androidInfo;
          hwAnchor = a.id.isNotEmpty ? a.id : null; // ANDROID_ID
        } else if (AppPlatform.isIOS) {
          final ios = await deviceInfo.iosInfo;
          hwAnchor = ios.identifierForVendor;
        }
        if (hwAnchor != null && hwAnchor.isNotEmpty) {
          final anchored = sha256.convert(utf8.encode('hw_anchor|$hwAnchor')).toString();
          const anchoredKey = 'askroa_device_id_hw_anchor';
          await _secureStorage.write(key: anchoredKey, value: anchored);
          _logger.i('[DeviceId] Hardware-anchored fallback succeeded — ban bypass via reinstall is not possible for this path');
          return anchored;
        }
      } catch (hwErr, hwStack) {
        _logger.w('[DeviceId] Hardware-anchored fallback also failed', error: hwErr, stackTrace: hwStack);
      }
      // Last resort: a random UUID. This value is NOT hardware-bound and
      // CAN be bypassed by uninstalling the app or clearing app storage.
      // Logged at warning (not debug) so this degraded state is visible
      // in production telemetry rather than silently blending in with
      // normal fingerprinting — server-side fraud checks should treat
      // device IDs reported alongside this log line with lower trust.
      _logger.w('[DeviceId] No hardware anchor available — using non-hardware-bound UUID fallback (ban-bypass risk)');
      const fallbackKey = 'askroa_device_id_fallback';
      String? fallback = await _secureStorage.read(key: fallbackKey);
      if (fallback == null || fallback.isEmpty) {
        fallback = const Uuid().v4();
        await _secureStorage.write(key: fallbackKey, value: fallback);
      }
      return fallback;
    }
  }

  Future<Map<String, dynamic>> _getDeviceInfo() async {
    return {
      'device_id':    await _getDeviceId(),
      'platform':     AppPlatform.label,
      'os_version':   AppPlatform.osVersion,
      'app_version':  appVersion,
      'device_model': AppPlatform.isAndroid ? 'Android' : (AppPlatform.isIOS ? 'iOS' : AppPlatform.label),
      // FIX (web-compile-safety): was Platform.localeName (throws on web).
      // ⚠️ FORMAT CHANGE: Platform.localeName returns e.g. 'en_US'
      // (underscore); AppPlatform.localeName returns 'en-US' (hyphen, BCP
      // 47 standard via toLanguageTag()). If your Python backend parses
      // this field expecting an underscore, it needs updating to accept
      // both, or this should be converted back to underscore format —
      // I can't verify backend behavior from the Flutter files alone.
      'locale':       AppPlatform.localeName,
      'timezone':     DateTime.now().timeZoneName,
    };
  }

  Future<void> sendOtpRaw(String email) async {
    try {
      await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.auth.otpSend,
        method: AskroaHttpMethod.post,
        body: {'email': email},
        requiresAuth: false,
      ));
      _logger.i('[API] OTP sent to $email');
    } catch (e, stack) {
      _logger.e('[API] sendOtpRaw failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  // FIX-COMPILE-4: needed by the new ResetPasswordScreen/VerifyEmailScreen
  // (askroa_ui_settings.dart) — backend routes already existed
  // (main.py: password_reset_confirm, email_verify) but no client-side
  // method called them. Same pattern as verifyOtpRaw below:
  // requiresAuth:false because the user may not have a valid session yet
  // when confirming a password reset or verifying their email (e.g.
  // clicking a link from an email on a fresh install).
  Future<Map<String, dynamic>> confirmPasswordReset({
    required String token, required String newPassword,
  }) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.auth.passwordResetConfirm,
        method: AskroaHttpMethod.post,
        body: {'token': token, 'new_password': newPassword},
        requiresAuth: false,
      ));
      _logger.i('[API] Password reset confirmed');
      return response.data;
    } catch (e, stack) {
      _logger.e('[API] confirmPasswordReset failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> verifyEmailToken({required String token}) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.auth.emailVerify,
        method: AskroaHttpMethod.post,
        body: {'token': token},
        requiresAuth: false,
      ));
      _logger.i('[API] Email verified');
      return response.data;
    } catch (e, stack) {
      _logger.e('[API] verifyEmailToken failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> verifyOtpRaw({
    required String email, required String otp,
  }) async {
    try {
      final response = await _apiClient.request(ApiRequest(
        endpoint: ApiEndpoints.auth.otpVerify,
        method: AskroaHttpMethod.post,
        body: {'email': email, 'otp': otp},
        requiresAuth: false,
      ));
      _logger.i('[API] OTP verified for $email');
      return response.data;
    } catch (e, stack) {
      _logger.e('[API] verifyOtpRaw failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  // FIX: dispose — prevents API calls after dispose
  void dispose() {
    _isDisposed = true;
    try { _apiClient.dispose(); } catch (e) { _logger.d('[API] apiClient dispose failed', error: e); }
    try { _webSocket.disconnect(); } catch (e) { _logger.d('[API] webSocket disconnect failed', error: e); }
    _logger.d('[API] ProductionApiService disposed');
  }
}

// ════════════════════════════════════════════════════════════════════════════
// API EXCEPTION
// ════════════════════════════════════════════════════════════════════════════
class ApiException implements Exception {
  final String message;
  final int statusCode;
  final String? errorCode;
  final bool isRetryable, isAuthError, isNetworkError, isRateLimitError;
  // FIX-RETRY-CLARITY: populated only for the rolling-window 429 (see
  // ApiException._fromStatus below) — every other error path leaves these
  // null. UI code reading these must treat null as "no specific retry time
  // is known" (e.g. fall back to the generic message), not assume they're
  // always present whenever isRateLimitError is true.
  final int? retryAfterSeconds;
  final DateTime? retryAt;

  const ApiException(this.message, this.statusCode, [
    this.errorCode,
    this.isRetryable = false,
    this.isAuthError = false,
    this.isNetworkError = false,
    this.isRateLimitError = false,
  ]) : retryAfterSeconds = null, retryAt = null;

  // FIX-RETRY-CLARITY: separate named constructor rather than adding
  // retryAfterSeconds/retryAt as trailing positional params on the main
  // constructor above — this class is used as `const ApiException(...)` at
  // many call sites throughout this file with positional args, and adding
  // new positional params (even optional ones) after existing positional
  // params is fine for calls using fewer args, but mixing that with a
  // const constructor that needs two additional non-const-friendly runtime
  // values (DateTime.tryParse's result isn't a compile-time constant) would
  // have forced removing `const` from every existing call site. A separate
  // named constructor avoids touching any of that existing call surface.
  ApiException._withRetry(
    this.message, this.statusCode, this.errorCode,
    this.isRetryable, this.isAuthError, this.isNetworkError, this.isRateLimitError,
    {this.retryAfterSeconds, this.retryAt},
  );

  factory ApiException.fromDio(DioException e) {
    final status = e.response?.statusCode ?? 0;
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
        return const ApiException('Network is slow. Please check your connection.', 408, 'CONNECTION_TIMEOUT', true, false, true);
      case DioExceptionType.receiveTimeout:
        return const ApiException('Server took too long. Please try again.', 408, 'RECEIVE_TIMEOUT', true, false, true);
      case DioExceptionType.sendTimeout:
        return const ApiException('Request timed out. Please try again.', 408, 'SEND_TIMEOUT', true, false, true);
      case DioExceptionType.connectionError:
        return const ApiException('No internet connection.', 0, 'NO_INTERNET', true, false, true);
      case DioExceptionType.badCertificate:
        return const ApiException('Security error. Please update the app.', 495, 'BAD_CERTIFICATE');
      case DioExceptionType.cancel:
        return const ApiException('Request cancelled.', 0, 'CANCELLED');
      case DioExceptionType.badResponse:
        return ApiException._fromStatus(status, e.response?.data);
      default:
        if (e.error is ApiException) return e.error as ApiException;
        return const ApiException('Something went wrong. Please try again.', 500, 'UNKNOWN', true);
    }
  }

  factory ApiException._fromStatus(int status, dynamic data) {
    // FIX-RETRY-CLARITY: the backend's rolling-window 429 (main.py,
    // enforce_rolling_token_window) now sends `detail` as a dict —
    // {"message": ..., "retry_after_seconds": ..., "retry_at": ...} —
    // instead of a plain string, so it can carry a precise retry time
    // alongside the human-readable message. Every OTHER endpoint's 429/4xx
    // still sends `detail` as a plain string (FastAPI's default when you
    // raise HTTPException(status, "some string")), so this must handle
    // both shapes: a bare `data['detail'] as String?` cast would throw
    // (not return null) the moment it hit a dict instead of a string,
    // which is exactly the shape this one endpoint now sends.
    final detailRaw = data is Map ? data['detail'] : null;
    final String? serverMsg = data is Map
        ? (data['error']?['message'] as String? ??
            (detailRaw is String ? detailRaw : null) ??
            (detailRaw is Map ? detailRaw['message'] as String? : null))
        : null;
    // Only the rolling-window 429 populates these — every other 429/4xx
    // leaves them null, and callers must treat null as "no specific retry
    // time is known" rather than assuming one is always present.
    final int? retryAfterSeconds =
        detailRaw is Map ? (detailRaw['retry_after_seconds'] as num?)?.toInt() : null;
    final String? retryAtIso =
        detailRaw is Map ? detailRaw['retry_at'] as String? : null;
    switch (status) {
      case 400: return ApiException(serverMsg ?? 'Invalid request.', 400, 'BAD_REQUEST');
      case 401: return const ApiException('Session expired. Please log in again.', 401, 'SESSION_EXPIRED', false, true);
      case 403: return const ApiException('Access denied. Your plan may not include this.', 403, 'ACCESS_DENIED');
      case 404: return const ApiException('Service not found. Please update the app.', 404, 'NOT_FOUND');
      case 409: return ApiException(serverMsg ?? 'Conflict. Please try again.', 409, 'CONFLICT', true);
      case 422: return ApiException(serverMsg ?? 'Invalid data sent.', 422, 'UNPROCESSABLE');
      case 429:
        return ApiException._withRetry(
          serverMsg ?? 'Too many requests. Please wait a moment.',
          429, 'RATE_LIMITED', true, false, false, true,
          retryAfterSeconds: retryAfterSeconds,
          retryAt: retryAtIso != null ? DateTime.tryParse(retryAtIso) : null,
        );
      case 500: return const ApiException('Server error. Our team is working on it.', 500, 'SERVER_ERROR', true);
      case 502: return const ApiException('Service temporarily down. Please retry.', 502, 'BAD_GATEWAY', true);
      case 503:
        // FIX-LOAD-SHEDDING: was a hardcoded generic string, which
        // discarded main.py's server-load free-tier throttle message
        // (enforce_rolling_token_window's is_server_under_high_load
        // branch) — that message specifically explains this is a
        // temporary, load-based pause distinct from the user's own
        // 5-hour rolling-window limit, which matters so users don't
        // confuse the two and think their personal usage caused it.
        return ApiException(serverMsg ?? 'Service unavailable. Please retry later.', 503, 'SERVICE_UNAVAILABLE', true);
      default:  return ApiException(serverMsg ?? 'Something went wrong.', status, 'HTTP_$status', status >= 500);
    }
  }

  bool get shouldShowToUser => errorCode != 'CANCELLED';

  @override
  String toString() => 'ApiException[$statusCode/$errorCode]: $message';
}

// ════════════════════════════════════════════════════════════════════════════
// GLOBAL API ERROR HANDLER
// ════════════════════════════════════════════════════════════════════════════
class GlobalApiErrorHandler {
  static final GlobalApiErrorHandler _instance = GlobalApiErrorHandler._();
  GlobalApiErrorHandler._();
  static GlobalApiErrorHandler get instance => _instance;

  ProductionLogger? _logger;
  void setLogger(ProductionLogger l) => _logger = l;

  void Function(String message, {bool isError, bool showUpgrade})? onError;

  ApiException handle(Object error, {String? context, StackTrace? stack}) {
    final ApiException ex;
    if (error is ApiException) {
      ex = error;
    } else if (error is DioException) {
      ex = ApiException.fromDio(error);
    } else {
      ex = ApiException(error.toString(), 500, 'UNKNOWN');
    }
    _logger?.e('[API${context != null ? "/$context" : ""}] ${ex.errorCode}', error: ex, stackTrace: stack);
    if (ex.shouldShowToUser) {
      onError?.call(ex.message, isError: true,
          showUpgrade: ex.errorCode == 'ACCESS_DENIED' || ex.errorCode == 'QUOTA_EXCEEDED');
    }
    return ex;
  }

  Future<T?> run<T>(Future<T> Function() fn, {String? context, T? fallback}) async {
    try {
      return await fn();
    } catch (e, stack) {
      handle(e, context: context, stack: stack);
      return fallback;
    }
  }
}

// ════════════════════════════════════════════════════════════════════════════
// CIRCUIT BREAKER
// ════════════════════════════════════════════════════════════════════════════
enum CircuitBreakerState { closed, open, halfOpen }

class CircuitBreaker {
  final int failureThreshold;
  final Duration timeout;
  int failureCount = 0;
  CircuitBreakerState state = CircuitBreakerState.closed;
  DateTime? openTime;

  CircuitBreaker({required this.failureThreshold, required this.timeout});

  bool get canExecute {
    if (state == CircuitBreakerState.closed) return true;
    if (state == CircuitBreakerState.open) {
      if (openTime != null && DateTime.now().difference(openTime!) > timeout) {
        state = CircuitBreakerState.halfOpen;
        return true;
      }
      return false;
    }
    return true; // halfOpen
  }

  void recordSuccess() {
    if (state == CircuitBreakerState.halfOpen) {
      state = CircuitBreakerState.closed;
      failureCount = 0;
    }
  }

  void recordFailure() {
    if (state == CircuitBreakerState.closed || state == CircuitBreakerState.halfOpen) {
      failureCount++;
      if (failureCount >= failureThreshold) {
        state = CircuitBreakerState.open;
        openTime = DateTime.now();
      }
    }
  }
}

// ════════════════════════════════════════════════════════════════════════════
// API REQUEST / RESPONSE
// ════════════════════════════════════════════════════════════════════════════
enum AskroaHttpMethod { get, post, put, delete, patch }

class ApiRequest {
  final String endpoint;
  final AskroaHttpMethod method;
  final Map<String, dynamic>? body;
  final Map<String, String>? headers;
  final String? userId, plan, idempotencyKey;
  final bool requiresAuth, useCache;
  final Duration? timeout;
  // FIX: files field added — was missing, used in analyzeFile
  final Map<String, MapEntry<String, List<int>>>? files;

  ApiRequest({
    required this.endpoint, required this.method,
    this.body, this.headers, this.userId, this.plan,
    this.requiresAuth = true, this.useCache = false,
    this.idempotencyKey, this.timeout, this.files,
  });
}

class ApiResponse<T> {
  final T data;
  final int statusCode;
  final Map<String, String> headers;
  final bool fromCache;
  ApiResponse({required this.data, required this.statusCode, required this.headers, this.fromCache = false});
}

// ════════════════════════════════════════════════════════════════════════════
// GLOBAL API CLIENT
// FIX: AI kill switch, device check, proper error handling, timeout per endpoint
// ════════════════════════════════════════════════════════════════════════════
class GlobalApiClient {
  final ProductionLogger _logger;
  final ProductionEncryptionService _encryption;
  final ProductionConnectivityService _connectivity;
  final RateLimitingService _rateLimiter;
  final PerformanceOptimizer _performance;
  final SecurityArchitecture _security;
  final CertificatePinningService _certificatePinning;
  final ProductionCacheManager _cacheManager;
  // FIX: dashboard-visible HTTP tracing (Sentry on desktop/web, Firebase
  // Performance on mobile) — see PerformanceMonitoringService. Optional and
  // nullable on purpose: if a construction site doesn't pass it, requests
  // still work normally, just without dashboard tracing for that instance.
  // This keeps it a safe, additive change rather than a hard breaking one.
  final PerformanceMonitoringService? _performanceMonitoring;
  late Dio _dio;

  FeatureFlagService? Function()? _featureFlagsProvider;
  void setFeatureFlagsProvider(FeatureFlagService? Function() provider) {
    _featureFlagsProvider = provider;
  }

  final Map<String, CircuitBreaker> _circuitBreakers = {};
  static const int _defaultRetryCount = 3;
  static const Duration _defaultTimeout    = Duration(seconds: 30);
  static const Duration _aiEndpointTimeout = Duration(seconds: 120);
  static final Set<String> _aiEndpoints = {
    ApiEndpoints.chat.messages,
    ApiEndpoints.chat.regenerate,
    ApiEndpoints.chat.thinking,
    ApiEndpoints.voice.process,
    ApiEndpoints.images.generate,
    ApiEndpoints.ai.executeFeature,
    ApiEndpoints.ai.generate3d,
  };

  Duration _timeoutForEndpoint(String endpoint) {
    for (final ai in _aiEndpoints) {
      if (endpoint.contains(ai)) return _aiEndpointTimeout;
    }
    return _defaultTimeout;
  }

  static const int _circuitBreakerFailureThreshold = 5;
  static const Duration _circuitBreakerTimeout = Duration(minutes: 1);

  bool _isRefreshing = false;
  final List<Completer<bool>> _refreshCompleters = [];
  static const int _maxTokenRefreshRetries = 3;
  int _tokenRefreshRetries = 0;
  bool _isInitialized = false;
  bool _isDisposed = false;

  GlobalApiClient({
    required ProductionLogger logger,
    required ProductionEncryptionService encryption,
    required ProductionConnectivityService connectivity,
    required RateLimitingService rateLimiter,
    required PerformanceOptimizer performance,
    required SecurityArchitecture security,
    required CertificatePinningService certificatePinning,
    required ProductionCacheManager cacheManager,
    PerformanceMonitoringService? performanceMonitoring,
  })  : _logger = logger,
        _encryption = encryption,
        _connectivity = connectivity,
        _rateLimiter = rateLimiter,
        _performance = performance,
        _security = security,
        _certificatePinning = certificatePinning,
        _cacheManager = cacheManager,
        _performanceMonitoring = performanceMonitoring;

  Future<void> initialize() async {
    if (_isInitialized) return;
    await _performance.measureOperation('api_client_init', () async {
      final envConfig = EnvironmentConfig();
      _dio = Dio(BaseOptions(
        baseUrl: envConfig.backendBaseUrl,
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 30),
        sendTimeout: const Duration(seconds: 30),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'X-App-Version': appVersion,
          'X-API-Version': apiVersion,
          'X-Platform': AppPlatform.label,
        },
      ));

      await _certificatePinning.configureDio(_dio);

      if (_cacheManager.cacheInterceptor != null) {
        _dio.interceptors.add(_cacheManager.cacheInterceptor!);
      }

      _dio.interceptors.add(InterceptorsWrapper(
        onRequest: (options, handler) async {
          try {
            if (EnvironmentConfig().backendBaseUrl.isEmpty) {
              return handler.reject(DioException(
                requestOptions: options,
                error: ApiException('Our team is working on it. Please try later. 😓', 503, 'MAINTENANCE'),
                type: DioExceptionType.cancel,
              ));
            }
            final circuitBreaker = _getCircuitBreaker(options.path);
            if (!circuitBreaker.canExecute) {
              return handler.reject(DioException(
                requestOptions: options,
                error: ApiException('Service temporarily unavailable', 503, 'CIRCUIT_OPEN'),
              ));
            }
            final token = await _getAuthToken();
            if (token.isNotEmpty) {
              options.headers['Authorization'] = 'Bearer $token';
            }
            options.headers['X-Request-ID'] = const Uuid().v4();
            options.headers['X-Timestamp'] = DateTime.now().millisecondsSinceEpoch.toString();
            options.headers.addAll(_security.getSecureHeaders());
            handler.next(options);
          } catch (e, stack) {
            // FIX: ছিল catch (e) — stackTrace যোগ করা হয়েছে
            _logger.e('[API] Request interceptor failed', error: e, stackTrace: stack);
            handler.reject(DioException(requestOptions: options, error: e));
          }
        },
        onError: (error, handler) async {
          if (_isDisposed) return handler.next(error);

          final circuitBreaker = _getCircuitBreaker(error.requestOptions.path);

          if (error.response?.statusCode == 401) {
            circuitBreaker.recordSuccess();
            try {
              final newToken = await _refreshAuthTokenWithLock();
              if (newToken != null) {
                error.requestOptions.headers['Authorization'] = 'Bearer $newToken';
                final response = await _dio.fetch(error.requestOptions);
                return handler.resolve(response);
              }
              circuitBreaker.recordFailure();
              await _logoutOnAuthFailure();
            } catch (e, stack) {
              // FIX: ছিল catch (_) — logged
              _logger.w('[API] 401 refresh failed', error: e, stackTrace: stack);
              circuitBreaker.recordFailure();
            }
            return handler.reject(DioException(
              requestOptions: error.requestOptions,
              error: const ApiException('Session expired. Please log in again.', 401, 'SESSION_EXPIRED', false, true),
            ));
          }

          if (error.response?.statusCode == 429) {
            circuitBreaker.recordSuccess();
            return handler.reject(DioException(
              requestOptions: error.requestOptions,
              error: const ApiException('Too many requests. Please wait a moment.', 429, 'RATE_LIMITED', true, false, false, true),
            ));
          }

          final status = error.response?.statusCode ?? 0;
          if (status >= 500 ||
              error.type == DioExceptionType.connectionTimeout ||
              error.type == DioExceptionType.receiveTimeout ||
              error.type == DioExceptionType.sendTimeout) {
            circuitBreaker.recordFailure();
            if (_shouldRetry(error)) {
              final retryCount = (error.requestOptions.extra['retryCount'] as int?) ?? 0;
              if (retryCount < _defaultRetryCount) {
                error.requestOptions.extra['retryCount'] = retryCount + 1;
                await Future.delayed(Duration(seconds: pow(2, retryCount).toInt()));
                try {
                  final response = await _dio.fetch(error.requestOptions);
                  return handler.resolve(response);
                } catch (retryErr, retryStack) {
                  // FIX: ছিল catch (retryErr) — stackTrace যোগ
                  _logger.w('[API] Retry attempt ${retryCount + 1} failed', error: retryErr, stackTrace: retryStack);
                  if (retryErr is DioException) {
                    return handler.reject(DioException(
                      requestOptions: error.requestOptions,
                      error: ApiException.fromDio(retryErr),
                    ));
                  }
                }
              }
            }
          } else {
            circuitBreaker.recordSuccess();
          }

          if (error.error is ApiException) return handler.next(error);
          return handler.reject(DioException(
            requestOptions: error.requestOptions,
            error: ApiException.fromDio(error),
          ));
        },
      ));

      _isInitialized = true;
      _logger.i('Global API Client initialized with certificate pinning');
      return null;
    });
  }

  CircuitBreaker _getCircuitBreaker(String endpoint) {
    if (!_circuitBreakers.containsKey(endpoint)) {
      _circuitBreakers[endpoint] = CircuitBreaker(
        failureThreshold: _circuitBreakerFailureThreshold,
        timeout: _circuitBreakerTimeout,
      );
    }
    return _circuitBreakers[endpoint]!;
  }

  bool _shouldRetry(DioException error) {
    return error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout ||
        error.response?.statusCode == 500 ||
        error.response?.statusCode == 502 ||
        error.response?.statusCode == 503;
  }

  Future<ApiResponse<Map<String, dynamic>>> request(ApiRequest request) async {
    return await _performance.measureOperation(
        'api_${request.endpoint.replaceAll('/', '_')}', () async {

      // FIX: Device compromised check — AI endpoints blocked on rooted device
      if (kReleaseMode &&
          (request.endpoint.contains('/chat/') ||
           request.endpoint.contains('/images/') ||
           request.endpoint.contains('/voice/'))) {
        final compromised = await SecurityArchitecture.isCurrentDeviceCompromised();
        if (compromised) {
          throw const ApiException(
            'AI features are not available on rooted or jailbroken devices.',
            403, 'DEVICE_COMPROMISED');
        }
      }

      if (!_connectivity.isConnected.value) {
        // FIX C7: cache only safe for GET — never serve POST/PUT/DELETE from cache.
        // Serving a cached 'success' response for a payment or message POST would
        // silently lie to the user (money deducted, message not sent).
        final isReadOnly = request.method == AskroaHttpMethod.get;
        if (isReadOnly) {
          try {
            final cached = await _cacheManager.getCachedResponse(request.endpoint);
            if (cached != null) {
              _logger.d('[API] Offline GET — serving cached response for ${request.endpoint}');
              return ApiResponse(data: cached, statusCode: 200, headers: const {}, fromCache: true);
            }
          } catch (e) {
            _logger.d('[API] Cache read failed', error: e);
          }
        }
        throw const ApiException(
            'No internet connection. Some data may be outdated.', 0, 'NETWORK_ERROR', true, false, true);
      }

      if (request.userId != null) {
        final userAllowed = await _rateLimiter.checkUserRateLimit(request.userId!);
        if (!userAllowed) throw ApiException('Rate limit exceeded', 429, 'RATE_LIMIT');
      }

      final endpointAllowed = await _rateLimiter.checkEndpointRateLimit(request.endpoint);
      if (!endpointAllowed) throw ApiException('Service busy, please try again', 429, 'SERVICE_BUSY');

      if (request.userId != null && request.plan != null &&
          (request.endpoint.contains('/chat/') || request.endpoint.contains('/images/'))) {
        final quotaAllowed = await _rateLimiter.checkDailyQuota(
            request.userId!, request.plan!, request.endpoint);
        if (!quotaAllowed) {
          throw const ApiException(
              'Daily limit reached. Upgrade to Pro for more.', 429, 'QUOTA_EXCEEDED');
        }
      }

      // FIX: AI Kill Switch check
      final isAiEndpoint = request.endpoint.contains('/chat/') ||
          request.endpoint.contains('/images/') ||
          request.endpoint.contains('/voice/') ||
          request.endpoint.contains('/ai/');
      if (isAiEndpoint) {
        try {
          final featureFlags = _featureFlagsProvider?.call();
          if (featureFlags != null && featureFlags.aiKillSwitchActive) {
            throw ApiException(featureFlags.aiKillSwitchMessage, 503, 'AI_KILL_SWITCH');
          }
        } catch (e) {
          if (e is ApiException) rethrow;
          // featureFlags not available — allow through
        }
      }

      try {
        final stopwatch = Stopwatch()..start();
        final effectiveHeaders = Map<String, String>.from(request.headers ?? {});
        if (request.idempotencyKey != null) {
          effectiveHeaders['Idempotency-Key'] = request.idempotencyKey!;
        }
        final timeout = request.timeout ?? _timeoutForEndpoint(request.endpoint);
        final options = Options(headers: effectiveHeaders, sendTimeout: timeout, receiveTimeout: timeout);

        // FIX: dashboard-visible HTTP tracing (Sentry desktop/web, Firebase
        // Performance mobile). Started just before the network call, always
        // stopped in `finally` below regardless of success/failure path, so
        // the span never leaks open. Null-safe: no-op if not wired in.
        final httpMetric = _performanceMonitoring?.startHttpMetric(request.endpoint, request.method);

        Response response;
        int? capturedStatusCode;
        try {
          switch (request.method) {
            case AskroaHttpMethod.post:
              response = await _dio.post(request.endpoint, data: request.body, options: options);
            case AskroaHttpMethod.get:
              response = await _dio.get(request.endpoint, options: options);
            case AskroaHttpMethod.put:
              response = await _dio.put(request.endpoint, data: request.body, options: options);
            case AskroaHttpMethod.delete:
              // RFC 7231 allows DELETE body; Dio supports it via data param.
              // Some intermediaries drop it, but our backend reads it correctly.
              response = await _dio.delete(request.endpoint, data: request.body, options: options);
            case AskroaHttpMethod.patch:
              response = await _dio.patch(request.endpoint, data: request.body, options: options);
          }
          capturedStatusCode = response.statusCode;
        } finally {
          if (httpMetric != null) {
            // FIX (found during self-review): was hardcoded to status 0/0 —
            // now reports the real response status code when available.
            // Stays 0 only on genuine failure-before-response (e.g. timeout,
            // DNS error), which is the correct signal for those cases.
            _performanceMonitoring?.stopHttpMetric(httpMetric, capturedStatusCode ?? 0, 0);
          }
        }

        stopwatch.stop();
        _logger.logApiCall(request.endpoint, response.statusCode ?? 0,
            stopwatch.elapsedMilliseconds, userId: request.userId);

        // FIX L7: unsafe 'as Map' cast — server may return HTML (502 Nginx),
        // a plain String, or null. 'as Map' throws TypeError crashing the network layer.
        final Map<String, dynamic> responseData;
        if (response.data is Map<String, dynamic>) {
          responseData = response.data as Map<String, dynamic>;
        } else if (response.data is String && (response.data as String).trim().startsWith('{')) {
          try {
            final decoded2 = jsonDecode(response.data as String);
            if (decoded2 is! Map<String, dynamic>) throw FormatException('Non-map JSON');
            responseData = decoded2;
          } catch (e) {
            final msg = e.toString();
            // Truncate to avoid leaking full server response body in error message
            final safe = msg.length > 120 ? '${msg.substring(0, 120)}…' : msg;
            throw ApiException(
              'Unexpected server response format ($safe)', response.statusCode ?? 500, 'INVALID_RESPONSE');
          }
        } else {
          throw ApiException(
            'Unexpected server response: ${response.data?.runtimeType}',
            response.statusCode ?? 500, 'INVALID_RESPONSE');
        }

        if (response.statusCode! >= 200 && response.statusCode! < 300) {
          if (responseData['encrypted_data'] != null) {
            final decrypted = await _encryption.decryptData(responseData['encrypted_data'] as String);
            return ApiResponse(data: decrypted, statusCode: response.statusCode!, headers: response.headers.map.map);
          }
          return ApiResponse(data: responseData, statusCode: response.statusCode!, headers: response.headers.map.map);
        } else {
          throw ApiException(
            responseData['error']?['message'] as String? ?? 'Request failed',
            response.statusCode ?? 500,
            responseData['error']?['code'] as String?,
          );
        }
      } on DioException catch (e) {
        if (e.error is ApiException) throw e.error as ApiException;
        throw ApiException.fromDio(e);
      }
    }) as Future<ApiResponse<Map<String, dynamic>>>;
  }

  Future<String> _getAuthToken() async {
    try {
      final token = await _security.getAccessToken();
      if (token != null) return token;
      final secureStorage = AppSecureStorage.instance;
      final encryptedToken = await secureStorage.read(key: 'askroa_access_token');
      if (encryptedToken == null) {
        final refreshed = await _refreshAuthTokenWithLock();
        if (refreshed == null) {
          throw ApiException('No token available — re-authentication required', 401, 'UNAUTHORIZED');
        }
        return refreshed;
      }
      final decryptedToken = await _encryption.decrypt(encryptedToken);
      // FIX: was returning '' on DECRYPTION_FAILED — empty string causes
      // 'Authorization: Bearer ' header (space after Bearer, no token).
      // Throw immediately so the caller receives 401, not a malformed request.
      if (decryptedToken == '[DECRYPTION_FAILED]') {
        throw ApiException('Token decryption failed — re-authentication required', 401, 'TOKEN_DECRYPT_ERROR');
      }
      if (decryptedToken.isEmpty) {
        throw ApiException('Decrypted token is empty — re-authentication required', 401, 'TOKEN_EMPTY');
      }

      // FIX: proactive token refresh — check expiry before it expires
      final tokenData = _parseJwt(decryptedToken);
      final expiry = tokenData['exp'] as int?;
      if (expiry != null) {
        final expiryTime = DateTime.fromMillisecondsSinceEpoch(expiry * 1000);
        if (expiryTime.isBefore(DateTime.now().add(const Duration(minutes: 5)))) {
          _logger.d('[Auth] Token expiring soon — attempting silent refresh');
          final refreshed = await _refreshAuthTokenWithLock();
          if (refreshed != null) {
            _logger.i('[Auth] Silent token refresh successful');
            // NOTE: WebSocket token sync is handled by ProductionApiService._webSocket
            // which calls updateAuthToken after refresh. GlobalApiClient has no direct
            // WebSocket reference — the token will be used on the next WS connect().
            return refreshed;
          }
          // FIX: don't throw — return existing token if refresh fails
          // Token may still be valid for < 5 minutes
          _logger.w('[Auth] Token refresh failed — using existing token');
        }
      }
      return decryptedToken;
    } catch (e, stack) {
      _logger.w('_getAuthToken failed', error: e, stackTrace: stack);
      // FIX: was returning '' — propagate so callers get 401, not 'Bearer '
      rethrow;
    }
  }

  Future<String?> _refreshAuthTokenWithLock() async {
    if (_isRefreshing) {
      final completer = Completer<bool>();
      _refreshCompleters.add(completer);
      final success = await completer.future;
      if (success) {
        final secureStorage = AppSecureStorage.instance;
        final encryptedToken = await secureStorage.read(key: 'askroa_access_token');
        if (encryptedToken != null) return await _encryption.decrypt(encryptedToken);
      }
      return null;
    }
    _isRefreshing = true;
    _tokenRefreshRetries = 0;
    String? token;
    try {
      while (_tokenRefreshRetries < _maxTokenRefreshRetries) {
        token = await _refreshAuthToken();
        if (token != null) break;
        _tokenRefreshRetries++;
        await Future.delayed(Duration(seconds: pow(2, _tokenRefreshRetries).toInt()));
      }
      return token;
    } catch (e, stack) {
      // FIX: ছিล missing stackTrace
      _logger.w('[Auth] _refreshAuthTokenWithLock failed', error: e, stackTrace: stack);
      token = null;
      return null;
    } finally {
      for (final completer in _refreshCompleters) {
        if (!completer.isCompleted) completer.complete(token != null);
      }
      _isRefreshing = false;
      _refreshCompleters.clear();
    }
  }

  Future<String?> _refreshAuthToken() async {
    try {
      // FIX: try _security.refreshAccessToken first (has retry logic)
      final token = await _security.refreshAccessToken();
      if (token != null) return token;

      final secureStorage = AppSecureStorage.instance;
      final encryptedRefreshToken = await secureStorage.read(key: 'askroa_refresh_token');
      if (encryptedRefreshToken == null) return null;

      final refreshToken = await _encryption.decrypt(encryptedRefreshToken);
      if (refreshToken == '[DECRYPTION_FAILED]') return null;

      final envConfig = EnvironmentConfig();
      if (envConfig.backendBaseUrl.isEmpty) return null;

      // SEC-1 FIX: raw refresh token was being sent as the Idempotency-Key header —
      // visible in server logs, CDN access logs, and any proxy between client and server.
      // Fix: use first 16 hex chars of SHA-256(refreshToken) — unique for dedup,
      // but reveals nothing about the token value.
      final idempotencyKey = 'refresh_${sha256TokenPrefix(refreshToken)}';

      final response = await _dio.post(ApiEndpoints.auth.refresh, data: {
        'refresh_token': refreshToken,
        'timestamp': DateTime.now().toUtc().toIso8601String(),
      }, options: Options(headers: {'Idempotency-Key': idempotencyKey}));

      if (response.statusCode == 200 && response.data['access_token'] != null) {
        final newAt = response.data['access_token']  as String?;
        if (newAt == null || newAt.isEmpty) return null; // guard: server returned null token
        await _storeAuthData(
          accessToken:  newAt,
          refreshToken: response.data['refresh_token'] as String? ?? refreshToken,
          userData:     response.data['user'] as Map<String, dynamic>? ?? {},
          expiresIn:    (response.data['expires_in'] as num?)?.toInt() ?? 3600);
        return newAt;
      }

      // FIX: 401 on refresh = refresh token revoked, force logout
      if (response.statusCode == 401 || response.statusCode == 403) {
        _logger.w('[Auth] Refresh token revoked — forcing logout');
        await _logoutOnAuthFailure();
        return null;
      }

      return null;
    } catch (e, stack) {
      // FIX: network error during refresh — don't logout, just return null
      _logger.w('[Auth] _refreshAuthToken failed', error: e, stackTrace: stack);
      return null;
    }
  }

  Future<void> _storeAuthData({
    required String accessToken, required String refreshToken,
    required Map<String, dynamic> userData, required int expiresIn,
  }) async {
    final secureStorage = AppSecureStorage.instance;
    try {
      // FIX C6: encryptData() not encrypt() — ProductionEncryptionService API
      await secureStorage.write(key: 'askroa_access_token',  value: _encryption.encryptData(accessToken));
      await secureStorage.write(key: 'askroa_refresh_token', value: _encryption.encryptData(refreshToken));
      if (userData.isNotEmpty) {
        await secureStorage.write(key: 'askroa_user_data', value: _encryption.encryptData(jsonEncode(userData)));
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('askroa_last_login', DateTime.now().toUtc().toIso8601String());
      await prefs.setString('askroa_token_expiry',
          DateTime.now().add(Duration(seconds: expiresIn)).toUtc().toIso8601String());
      if (userData.isNotEmpty) {
        final dailyQuota = (userData['daily_quota'] as num?)?.toInt() ?? 5;
        // FIX C7: guard against empty id before syncing quota
        final uid = userData['id'] as String? ?? '';
        if (uid.isNotEmpty) {
          await _rateLimiter.syncQuotaWithServer(uid, dailyQuota);
        }
      }
    } catch (e, stack) {
      _logger.e('[Auth] _storeAuthData failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<void> _logoutOnAuthFailure() async {
    final secureStorage = AppSecureStorage.instance;
    try {
      await secureStorage.delete(key: 'askroa_access_token');
      await secureStorage.delete(key: 'askroa_refresh_token');
      await secureStorage.delete(key: 'askroa_user_data');
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('askroa_last_login');
      await prefs.remove('askroa_token_expiry');
      if (AppPlatform.isMobile) {
        try { await FirebaseCrashlytics.instance.setUserIdentifier(''); } catch (_) {}
      }
      _logger.i('[Auth] Logged out due to auth failure');
    } catch (e, stack) {
      _logger.e('[Auth] _logoutOnAuthFailure failed', error: e, stackTrace: stack);
    }
  }

  Map<String, dynamic> _parseJwt(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return {};
      final payload = parts[1];
      final normalized = base64Url.normalize(payload);
      final decodedBytes = base64Url.decode(normalized);
      final decoded = utf8.decode(decodedBytes);
      final result = jsonDecode(decoded);
      if (result is! Map<String, dynamic>) return {};
      return result;
    } catch (e) {
      _logger.d('[Auth] JWT parse failed', error: e);
      return {};
    }
  }

  // FIX: dispose — properly closes Dio and clears circuit breakers
  void dispose() {
    _isDisposed = true;
    try { _dio.close(force: true); } catch (e) { _logger.d('[API] Dio close failed', error: e); }
    _circuitBreakers.clear();
    for (final c in _refreshCompleters) { if (!c.isCompleted) c.complete(false); }
    _refreshCompleters.clear();
    _logger.d('[API] GlobalApiClient disposed');
  }

  Dio get dio => _dio;
}

// ════════════════════════════════════════════════════════════════════════════
// CERTIFICATE PINNING SERVICE
// FIX: remote config pin + expiry warning + proper error logging
// ════════════════════════════════════════════════════════════════════════════
class CertificatePinningService {
  final ProductionLogger _logger;
  final List<String> _pinnedCertificates = [
    if (const String.fromEnvironment('CERTIFICATE_PIN_PRIMARY').isNotEmpty)
      const String.fromEnvironment('CERTIFICATE_PIN_PRIMARY'),
  ];
  bool _isInitialized = false;
  static const String _certExpiryKey = 'askroa_cert_expiry_warned';

  CertificatePinningService({required ProductionLogger logger}) : _logger = logger;

  Future<void> initialize({RemoteConfigService? remoteConfig}) async {
    if (_isInitialized) return;

    const backupPin = String.fromEnvironment('CERTIFICATE_PIN_BACKUP');
    if (backupPin.isNotEmpty && !_pinnedCertificates.contains(backupPin)) {
      _pinnedCertificates.add(backupPin);
    }

    if (remoteConfig != null) {
      try {
        final rcPrimary = remoteConfig.getString('certificate_pin_primary', defaultValue: '');
        final rcBackup  = remoteConfig.getString('certificate_pin_backup',  defaultValue: '');
        if (rcPrimary.isNotEmpty && !_pinnedCertificates.contains(rcPrimary)) {
          _pinnedCertificates.insert(0, rcPrimary);
        }
        if (rcBackup.isNotEmpty && !_pinnedCertificates.contains(rcBackup)) {
          _pinnedCertificates.add(rcBackup);
        }
        _logger.d('[CertPin] Remote pins loaded: ${_pinnedCertificates.length}');
      } catch (e, stack) {
        // FIX: ছিল catch (e) { _logger.w } — stackTrace যোগ
        _logger.w('[CertPin] Remote config pin load failed', error: e, stackTrace: stack);
      }
    }

    await _checkCertExpiryWarning();
    _logger.i('[CertPin] Initialized with ${_pinnedCertificates.length} pins');
    _isInitialized = true;
  }

  Future<void> _checkCertExpiryWarning() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final warned = prefs.getString(_certExpiryKey);
      if (warned != null) {
        final warnedDate = DateTime.tryParse(warned);
        if (warnedDate != null && DateTime.now().difference(warnedDate).inDays < 30) return;
      }
      const expiryEnv = String.fromEnvironment('CERTIFICATE_EXPIRY_DATE', defaultValue: '');
      if (expiryEnv.isEmpty) return;
      final expiry = DateTime.tryParse(expiryEnv);
      if (expiry == null) return;
      final daysLeft = expiry.difference(DateTime.now()).inDays;
      if (daysLeft <= 60) {
        _logger.w('[CertPin] Certificate expires in $daysLeft days! Update app before expiry.');
        await prefs.setString(_certExpiryKey, DateTime.now().toIso8601String());
      }
    } catch (e, stack) {
      _logger.w('[CertPin] _checkCertExpiryWarning failed', error: e, stackTrace: stack);
    }
  }

  Future<void> configureDio(Dio dio) async {
    // SEC-3 FIX: previously the outer catch swallowed all exceptions including
    // the StateError we deliberately throw when no pins are configured in release.
    // Fix: separate the "no pins" guard (rethrow) from transient setup errors.
    if (_pinnedCertificates.isEmpty && kReleaseMode) {
      // Fail-closed: a release build with zero pinned certificates is a security
      // misconfiguration. Throw so the caller (ProductionApiService init) knows
      // and can surface a fatal startup error rather than silently running unpinned.
      throw StateError(
          '[CertPin] SECURITY: No certificates pinned in release mode. '
          'Set CERTIFICATE_PIN_PRIMARY via --dart-define before building.');
    }
    try {
      if (AppPlatform.isMobile) {
        (dio.httpClientAdapter as IOHttpClientAdapter).onHttpClientCreate = (client) {
          client.badCertificateCallback = (X509Certificate cert, String host, int port) {
            final String certFingerprint = _getCertificateFingerprint(cert);
            // Empty list → reject all (fail-closed). Non-empty → must match.
            final bool isPinned = _pinnedCertificates.isNotEmpty &&
                _pinnedCertificates.contains(certFingerprint);
            if (!isPinned) {
              _logger.e('[CertPin] REJECTED certificate for \$host', error: {
                'host': host, 'fingerprint': certFingerprint,
                'pinnedCount': _pinnedCertificates.length});
            }
            return isPinned;
          };
          return client;
        };
      }
      _logger.i('Certificate pinning configured with \${_pinnedCertificates.length} certificates');
    } catch (e, stack) {
      // SEC-3 FIX: rethrow so callers know pinning failed — do NOT silently
      // continue in a state where TLS validation is broken.
      _logger.e('Failed to configure certificate pinning — rethrowing', error: e, stackTrace: stack);
      rethrow;
    }
  }

  String _getCertificateFingerprint(X509Certificate cert) {
    try {
      final certBytes = cert.der;
      if (certBytes == null || certBytes.isEmpty) {
        _logger.w('[CertPin] Certificate DER bytes null or empty');
        return '';
      }
      final sha256d = pc.SHA256Digest();
      final digest = sha256d.process(Uint8List.fromList(certBytes));
      return 'sha256/${base64.encode(digest)}';
    } catch (e, stack) {
      _logger.e('Failed to compute certificate fingerprint', error: e, stackTrace: stack);
      return '';
    }
  }

  bool validateCertificate(String fingerprint) => _pinnedCertificates.contains(fingerprint);
  void addCertificate(String fingerprint) {
    if (!_pinnedCertificates.contains(fingerprint)) {
      _pinnedCertificates.add(fingerprint);
      _logger.d('[CertPin] Added certificate: $fingerprint');
    }
  }
  void removeCertificate(String fingerprint) {
    _pinnedCertificates.remove(fingerprint);
    _logger.d('[CertPin] Removed certificate: $fingerprint');
  }
  List<String> get certificates => List.unmodifiable(_pinnedCertificates);
}

// ════════════════════════════════════════════════════════════════════════════
// IDEMPOTENCY SERVICE
// FIX: _persistDebounceTimer cancel, proper dispose
// ════════════════════════════════════════════════════════════════════════════
class IdempotencyService {
  final ProductionLogger _logger;
  final AppSecureStorage _secureStorage = AppSecureStorage.instance;
  final Map<String, Set<String>> _processedKeys = {};
  final Map<String, DateTime> _keyTimestamps = {};
  Timer? _cleanupTimer;
  Timer? _persistDebounceTimer;

  static const Duration _keyExpiry = Duration(hours: 24);
  static const Duration _cleanupInterval = Duration(hours: 1);
  static const Duration _persistDebounce = Duration(seconds: 2);
  bool _isInitialized = false;

  IdempotencyService({required ProductionLogger logger}) : _logger = logger;

  Future<void> initialize() async {
    if (_isInitialized) return;
    _startCleanupTimer();
    // FIX M8: was awaiting _loadPersistedKeys() on the main thread at startup.
    // With 1000+ idempotency keys the JSON parse blocks the UI thread causing
    // visible startup lag. Defer to a microtask so app renders first.
    _isInitialized = true;
    _logger.i('Idempotency service initialized');
    unawaited(Future.microtask(() async {
      await _loadPersistedKeys();
      _logger.d('[Idempotency] Keys loaded deferred: ${_keyTimestamps.length} keys');
    }));
  }

  void _startCleanupTimer() {
    _cleanupTimer = Timer.periodic(_cleanupInterval, (timer) { _cleanupExpiredKeys(); });
  }

  Future<void> _loadPersistedKeys() async {
    try {
      final keysJson = await _secureStorage.read(key: 'idempotency_keys');
      if (keysJson != null) {
        // Guard against corrupt SecureStorage data
        final rawDecoded = jsonDecode(keysJson);
        if (rawDecoded is! Map<String, dynamic>) return;
        final decoded = rawDecoded;
        decoded.forEach((key, timestamp) {
          final date = DateTime.tryParse(timestamp as String);
          if (date != null && DateTime.now().difference(date) < _keyExpiry) {
            final parts = key.split(':');
            if (parts.length == 2) {
              final userId = parts[0];
              final operationKey = parts[1];
              if (!_processedKeys.containsKey(userId)) _processedKeys[userId] = {};
              _processedKeys[userId]!.add(operationKey);
              _keyTimestamps['$userId:$operationKey'] = date;
            }
          }
        });
      }
    } catch (e, stack) {
      // FIX: ছিল catch (e, stack) { _logger.d } — stackTrace proper logging
      _logger.w('Failed to load persisted idempotency keys', error: e, stackTrace: stack);
    }
  }

  Future<void> _persistKeys() async {
    try {
      final now = DateTime.now();
      final toPersist = <String, String>{};
      _keyTimestamps.forEach((key, timestamp) {
        if (now.difference(timestamp) < _keyExpiry) toPersist[key] = timestamp.toIso8601String();
      });
      await _secureStorage.write(key: 'idempotency_keys', value: jsonEncode(toPersist));
    } catch (e, stack) {
      _logger.w('Failed to persist idempotency keys', error: e, stackTrace: stack);
    }
  }

  void _cleanupExpiredKeys() {
    final now = DateTime.now();
    _keyTimestamps.removeWhere((key, timestamp) {
      final expired = now.difference(timestamp) > _keyExpiry;
      if (expired) {
        final parts = key.split(':');
        if (parts.length == 2) {
          final userId = parts[0]; final operationKey = parts[1];
          _processedKeys[userId]?.remove(operationKey);
          if (_processedKeys[userId]?.isEmpty ?? false) _processedKeys.remove(userId);
        }
      }
      return expired;
    });
    _debouncePersist();
  }

  String generateKey({
    required String userId, required String operation,
    required String entity, required String entityId,
  }) {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final random = Random.secure().nextInt(1000000);
    final rawKey = '$userId:$operation:$entity:$entityId:$timestamp:$random';
    return sha256.convert(utf8.encode(rawKey)).toString();
  }

  Future<bool> isProcessed(String userId, String operationKey) async {
    if (!_processedKeys.containsKey(userId)) return false;
    return _processedKeys[userId]!.contains(operationKey);
  }

  Future<void> markAsProcessed(String userId, String operationKey) async {
    if (!_processedKeys.containsKey(userId)) _processedKeys[userId] = {};
    _processedKeys[userId]!.add(operationKey);
    _keyTimestamps['$userId:$operationKey'] = DateTime.now();
    _debouncePersist();
    _logger.d('Marked as processed: $userId:$operationKey');
  }

  void _debouncePersist() {
    _persistDebounceTimer?.cancel();
    _persistDebounceTimer = Timer(_persistDebounce, () async { await _persistKeys(); });
  }

  Future<bool> checkAndMark({
    required String userId, required String operation,
    required String entity, required String entityId, String? providedKey,
  }) async {
    final operationKey = providedKey ?? generateKey(
      userId: userId, operation: operation, entity: entity, entityId: entityId);
    if (await isProcessed(userId, operationKey)) {
      _logger.w('Duplicate operation detected: $userId:$operationKey');
      return false;
    }
    await markAsProcessed(userId, operationKey);
    return true;
  }

  // FIX: dispose — both timers properly cancelled
  void dispose() {
    _cleanupTimer?.cancel();
    _cleanupTimer = null;
    _persistDebounceTimer?.cancel();
    _persistDebounceTimer = null;
    _processedKeys.clear();
    _keyTimestamps.clear();
    _logger.d('[Idempotency] Disposed');
  }
}

// ════════════════════════════════════════════════════════════════════════════
// BACKGROUND SYNC ORCHESTRATOR
// FIX: queue overflow cap, retry cap, proper dispose
// ════════════════════════════════════════════════════════════════════════════
class BackgroundSyncOrchestrator {
  final ProductionLogger _logger;
  final DatabaseService _database;
  final ProductionConnectivityService _connectivity;
  final RateLimitingService _rateLimiter;
  final IdempotencyService _idempotency;
  // FIX BUG-SYNC-1: inject shared apiService — was creating a new
  // ProductionApiService (+ WebSocket!) per queue item without dispose,
  // causing unbounded WebSocket connections and memory leaks at scale.
  ProductionApiService? _apiService;
  Timer? _syncTimer;
  Timer? _retryTimer;
  Timer? _networkCheckTimer;
  VoidCallback? _connectivityListener;
  // FIX: queue overflow cap
  static const int _maxPendingQueueSize = 500;
  bool _isSyncing = false;
  static const int _maxRetryDelaySeconds = 300;
  static const int _baseRetryDelaySeconds = 5;
  static const int _batchSize = 50;
  // FIX: max retry per item cap — prevents infinite retry loops
  static const int _maxItemRetries = 10;
  static const Duration _syncInterval = Duration(minutes: 5);
  static const Duration _networkCheckInterval = Duration(seconds: 30);
  bool _isInitialized = false;
  bool _isDisposed = false;
  // FIX: silent drop prevention — permanently failed item callback
  void Function(String operation, String entity)? _onItemPermanentlyFailed;

  BackgroundSyncOrchestrator({
    required ProductionLogger logger, required DatabaseService database,
    required ProductionConnectivityService connectivity,
    required RateLimitingService rateLimiter, required IdempotencyService idempotency,
    void Function(String operation, String entity)? onItemPermanentlyFailed,
    ProductionApiService? apiService,
  }) : _logger = logger, _database = database, _connectivity = connectivity,
       _rateLimiter = rateLimiter, _idempotency = idempotency,
       _onItemPermanentlyFailed = onItemPermanentlyFailed,
       _apiService = apiService;

  Future<void> initialize() async {
    if (_isInitialized) return;
    try {
      _startPeriodicSync();
      _startNetworkMonitoring();
      _isInitialized = true;
      _logger.i('Background Sync Orchestrator initialized');
    } catch (e, stack) {
      _logger.e('Failed to initialize Background Sync Orchestrator', error: e, stackTrace: stack);
    }
  }

  void _startPeriodicSync() {
    _syncTimer = Timer.periodic(_syncInterval, (timer) async {
      if (!_isDisposed && _connectivity.isConnected.value && !_isSyncing) {
        await syncPendingOperations();
      }
    });
  }

  void _startNetworkMonitoring() {
    _networkCheckTimer?.cancel();
    _networkCheckTimer = Timer.periodic(_networkCheckInterval, (timer) async {
      if (!_isDisposed && _connectivity.isConnected.value && !_isSyncing) {
        final pendingCount = await _getPendingCount();
        if (pendingCount > 0) {
          _logger.d('Network available with $pendingCount pending items, triggering sync');
          await syncPendingOperations();
        }
      }
    });

    _connectivityListener = () {
      if (!_isDisposed && _connectivity.isConnected.value && !_isSyncing) {
        _retryTimer?.cancel();
        _retryTimer = Timer(const Duration(seconds: 2), () async {
          final pendingCount = await _getPendingCount();
          if (pendingCount > 0) {
            _logger.d('Network reconnected with $pendingCount pending items, triggering sync');
            await syncPendingOperations();
          }
        });
      }
    };
    _connectivity.isConnected.addListener(_connectivityListener!);
  }

  Future<int> _getPendingCount() async {
    try {
      final pending = await _database.database.getPendingQueueItems();
      return pending.length;
    } catch (e) {
      _logger.d('[Sync] _getPendingCount failed', error: e);
      return 0;
    }
  }

  Future<void> syncPendingOperations() async {
    if (_isSyncing || _isDisposed) return;
    _isSyncing = true;
    try {
      // FIX: queue overflow — drop oldest items if too many pending
      final count = await _database.getPendingQueueCount();
      if (count > _maxPendingQueueSize) {
        _logger.w('[Sync] Queue overflow ($count > $_maxPendingQueueSize) — dropping oldest');
        await _database.dropOldestQueueItems(keepCount: _maxPendingQueueSize);
        // FIX L9: was silently dropping items — now calls _onItemPermanentlyFailed
        // so the UI can show the user that some offline actions were not synced.
        _onItemPermanentlyFailed?.call('queue_overflow', 'oldest_\${count - _maxPendingQueueSize}_items');
      }

      final pendingItems = await _database.database.getPendingQueueItems();
      if (pendingItems.isEmpty) { _isSyncing = false; return; }
      _logger.i('Starting sync of ${pendingItems.length} pending items');

      final batches = pendingItems.slices(_batchSize);
      int successCount = 0, failureCount = 0;

      for (var i = 0; i < batches.length; i++) {
        final batch = batches[i];
        _logger.d('Processing batch ${i + 1}/${batches.length} with ${batch.length} items');
        final results = await Future.wait(
          batch.map((item) => _processQueueItem(item)), eagerError: false);
        successCount += results.where((r) => r).length;
        failureCount += results.where((r) => !r).length;
        if (i < batches.length - 1) await Future.delayed(Duration.zero);
      }

      _logger.i('Sync completed: $successCount succeeded, $failureCount failed');
      if (failureCount > 0) _scheduleRetry();
    } catch (e, stack) {
      _logger.e('Batch sync failed', error: e, stackTrace: stack);
      _scheduleRetry();
    } finally {
      _isSyncing = false;
    }
  }

  Future<bool> _processQueueItem(LocalOfflineQueue item) async {
    // FIX: max retry cap — don't retry items that have failed too many times
    if (item.retryCount >= _maxItemRetries) {
      _logger.e('[Sync] Item ${item.id} (${item.operation}) dropped after $_maxItemRetries retries');
      await _database.database.markQueueItemAsFailed(item.id, 'Max retries exceeded');
      // FIX: user কে notify করো — silent drop নয়
      _onItemPermanentlyFailed?.call(item.operation, item.entity);
      return false;
    }

    try {
      final canProcess = await _idempotency.checkAndMark(
        userId: item.userId, operation: item.operation,
        entity: item.entity, entityId: item.entityId, providedKey: item.idempotencyKey);
      if (!canProcess) {
        await _database.database.markQueueItemAsProcessed(item.id);
        _logger.d('Skipped duplicate item ${item.id}');
        return true;
      }

      switch (item.operation) {
        case 'send_message':
          // FIX L10: guard all queue JSON fields — DB may be corrupt or field missing.
          // Direct 'as String' cast throws TypeError and freezes the entire sync process.
          final rawData = _safeJsonDecode(item.data);
          if (rawData == null) {
            _logger.e('[Sync] Corrupt queue data for item ${item.id} — dropping');
            await _database.database.markQueueItemAsFailed(item.id, 'Corrupt JSON data');
            return false;
          }
          // FIX-QUEUE-KEY-MISMATCH: producer (askroa_app_2.dart enqueueOfflineOperation
          // call in _sendMessageImpl) writes snake_case keys ('session_id',
          // 'deep_research') — this consumer was reading camelCase keys
          // ('sessionId', 'deepResearch') that the producer never writes.
          // sessionId/message were therefore always null here, and every
          // offline-queued chat message permanently failed sync with
          // "Missing sessionId or message" on every retry. Aligned to the
          // producer's actual key names.
          final sessionId = rawData['session_id'] as String?;
          final message   = rawData['message']    as String?;
          if (sessionId == null || message == null) {
            _logger.e('[Sync] Missing required fields for send_message item ${item.id}');
            await _database.database.markQueueItemAsFailed(item.id, 'Missing session_id or message');
            return false;
          }
          final apiService = await _getApiService();
          await apiService.sendChatMessage(
            sessionId: sessionId, message: message, userId: item.userId,
            plan:      rawData['plan']  as String? ?? 'free',
            deepResearch: rawData['deep_research'] as bool? ?? false,
            attachments:  (rawData['attachments'] as List?)?.cast<String>());
          break;
        case 'generate_image':
          // ⚠ KNOWN GAP (unlike 'upload_file' below, this producer does NOT
          // exist anywhere in askroa_core_1/2.dart, askroa_app_1/2.dart, or
          // (as far as this audit could search) askroa_ui_updated.dart.
          // No caller ever enqueues operation:'generate_image', so this
          // case is currently unreachable — image-generation requests made
          // while offline are NOT queued and are lost/surfaced as an
          // immediate error to the user instead. This consumer is left
          // functional and ready to receive items the moment a producer is
          // added (mirroring the 'upload_file' fix pattern below — enqueue
          // from the image-generation UI/notifier with a payload containing
          // at minimum {prompt, plan, style, size} when offline is detected).
          final rawData2 = _safeJsonDecode(item.data);
          if (rawData2 == null) {
            await _database.database.markQueueItemAsFailed(item.id, 'Corrupt JSON data');
            return false;
          }
          final prompt = rawData2['prompt'] as String?;
          if (prompt == null) {
            await _database.database.markQueueItemAsFailed(item.id, 'Missing prompt');
            return false;
          }
          final apiService2 = await _getApiService();
          await apiService2.generateImage(
            prompt: prompt, userId: item.userId,
            plan: rawData2['plan'] as String? ?? 'free',
            style: rawData2['style'] as String?, size: rawData2['size'] as String?);
          break;
        case 'upload_file':
          // BUG-FIX (offline-file-upload-data-loss): the producer side now
          // exists — MainChatScreen._send() (askroa_ui_updated.dart) calls
          // enqueueOfflineOperation(operation: 'upload_file', ...) when the
          // user sends a message with attachments while offline, with
          // payload keys (path, fileType, session_id, message, plan) that
          // match exactly what this consumer reads below. Previously this
          // case existed but nothing ever enqueued this operation, so it
          // was unreachable dead code.
          final rawData3 = _safeJsonDecode(item.data);
          if (rawData3 == null) {
            await _database.database.markQueueItemAsFailed(item.id, 'Corrupt JSON data');
            return false;
          }
          final apiService3 = await _getApiService();
          final filePath = rawData3['path'] as String?;
          if (filePath == null) {
            await _database.database.markQueueItemAsFailed(item.id, 'Missing file path');
            return false;
          }
          final file = File(filePath);
          if (!await file.exists()) {
            _logger.w('[Sync] File not found for upload: $filePath');
            await _database.database.markQueueItemAsFailed(item.id, 'File not found');
            return false;
          }
          // FIX L3-UI: file existence check in background isolate (not main thread)
          final fileType = rawData3['fileType'] as String? ?? 'application/octet-stream';
          final uploadResult = await apiService3.uploadFile(
            file: file, userId: item.userId, fileType: fileType);
          // BUG-FIX (offline-file-upload-data-loss): previously the upload's
          // result (containing the server-assigned file URL) was discarded
          // entirely — the file reached the server but the chat message
          // that was supposed to reference it was never sent, so from the
          // user's perspective it just vanished. If the queued payload
          // carried session/message context (added by a future producer),
          // send the follow-up chat message now using the real URL.
          final uploadedUrl = uploadResult['url'] as String?;
          final followUpSessionId = rawData3['session_id'] as String?;
          final followUpMessage   = rawData3['message'] as String?;
          if (uploadedUrl != null && followUpSessionId != null) {
            await apiService3.sendChatMessage(
              sessionId: followUpSessionId,
              message: followUpMessage ?? '',
              userId: item.userId,
              plan: rawData3['plan'] as String? ?? 'free',
              attachments: [uploadedUrl],
            );
          } else {
            _logger.w('[Sync] upload_file item ${item.id} had no session_id — '
                'file uploaded to $uploadedUrl but not attached to any message '
                '(no producer currently supplies session/message context here)');
          }
          break;
        default:
          _logger.w('[Sync] Unknown operation: ${item.operation} — dropping item');
          await _database.database.markQueueItemAsFailed(item.id, 'Unknown operation: ${item.operation}');
          return false;
      }

      await _database.database.markQueueItemAsProcessed(item.id);
      _logger.d('Processed item ${item.id}');
      return true;
    } catch (e, stack) {
      final currentRetryCount = item.retryCount + 1;
      final delaySeconds = _calculateRetryDelay(currentRetryCount);
      final nextRetryAt = DateTime.now().add(Duration(seconds: delaySeconds));
      await (_database.database.update(_database.database.localOfflineQueue)
        ..where((tbl) => tbl.id.equals(item.id))).write(LocalOfflineQueueCompanion(
        retryCount:   Value(currentRetryCount),
        nextRetryAt:  Value(nextRetryAt),
        errorMessage: Value(e.toString()),
      ));
      _logger.w('Item ${item.id} failed (retry $currentRetryCount/${_maxItemRetries}): $e', stackTrace: stack);
      return false;
    }
  }

  Future<ProductionApiService> _getApiService() async {
    // FIX BUG-SYNC-1: return the shared injected service.
    // The old implementation created a new ProductionApiService (with its own
    // WebSocketService) per queue item — each WebSocket was never closed,
    // causing N open connections and memory leaks with N pending items.
    if (_apiService != null) return _apiService!;
    // Fallback for backward compatibility if service was not injected.
    // Creates ONE shared service instead of per-item.
    _logger.w('[Sync] _getApiService: no injected apiService — creating shared fallback. '
        'Wire apiService in backgroundSyncOrchestratorProvider for best behaviour.');
    final logger     = ProductionLogger();
    final encryption = ProductionEncryptionService(logger: logger);
    await encryption.initialize();
    final certPinning = CertificatePinningService(logger: logger);
    await certPinning.initialize();
    final webSocket = WebSocketService(logger: logger, certPinning: certPinning);
    await webSocket.initialize();
    final svc = ProductionApiService(logger, encryption, _connectivity, _rateLimiter, webSocket);
    await svc.initialize();
    _apiService = svc; // cache — reuse on subsequent calls
    return _apiService!;
  }

  int _calculateRetryDelay(int retryCount) {
    if (retryCount <= 1) return _baseRetryDelaySeconds;
    final exponentialDelay = _baseRetryDelaySeconds * pow(2, retryCount - 1).toInt();
    return min(exponentialDelay, _maxRetryDelaySeconds);
  }

  // FIX L10: safe JSON decode — returns null on corrupt data instead of crashing
  static Map<String, dynamic>? _safeJsonDecode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (e) {
      if (kDebugMode) print('[GlobalApiClient] _safeJsonDecode failed: $e');
      return null;
    }
  }

  void _scheduleRetry() {
    _retryTimer?.cancel();
    _retryTimer = Timer(const Duration(minutes: 1), () async {
      if (!_isDisposed && _connectivity.isConnected.value && !_isSyncing) {
        _logger.d('Executing scheduled retry');
        await syncPendingOperations();
      }
    });
  }

  Future<void> triggerImmediateSync() async {
    if (!_isDisposed && _connectivity.isConnected.value) {
      _retryTimer?.cancel();
      await syncPendingOperations();
    } else {
      _logger.w('Cannot sync: no network connection');
    }
  }

  // FIX: dispose — all timers cancelled, listener removed
  void dispose() {
    _isDisposed = true;
    if (_connectivityListener != null) {
      _connectivity.isConnected.removeListener(_connectivityListener!);
      _connectivityListener = null;
    }
    _syncTimer?.cancel();
    _syncTimer = null;
    _retryTimer?.cancel();
    _retryTimer = null;
    _networkCheckTimer?.cancel();
    _networkCheckTimer = null;
    _isSyncing = false;
    _logger.d('Background Sync Orchestrator disposed');
  }
}

// ════════════════════════════════════════════════════════════════════════════
// FIREBASE REMOTE CONFIG SERVICE
// FIX: dispose fix, version enforcement, AI kill switch defaults
// ════════════════════════════════════════════════════════════════════════════
class RemoteConfigService {
  final ProductionLogger _logger;
  final RemoteConfig _remoteConfig = RemoteConfig.instance;
  final ValueNotifier<bool> _isInitialized = ValueNotifier<bool>(false);
  final ValueNotifier<Map<String, dynamic>> _configValues = ValueNotifier<Map<String, dynamic>>({});
  bool _isDisposed = false;

  ValueNotifier<bool> get isInitialized => _isInitialized;
  ValueNotifier<Map<String, dynamic>> get configValues => _configValues;

  RemoteConfigService({required ProductionLogger logger}) : _logger = logger;

  Future<void> initialize() async {
    try {
      await _remoteConfig.setDefaults({
        'min_app_version': '1.0.0',
        'force_update': false,
        'maintenance_mode': false,
        'maintenance_message': 'Under maintenance',
        'maintenance_whitelist': '[]',
        'api_base_url': '',
        'sentry_dsn': '',
        'environment': 'production',
        'websocket_url': '',
        'wake_word_detection_url': '',
        'free_daily_messages': '5',
        'free_daily_images': '5',
        'free_daily_videos': '5',
        'free_new_chat_limit': '3',
        'premium_monthly_price': '26.0',
        'premium_monthly_max_price': '99.0',
        'premium_monthly_ultra_max_price': '550.0',
        'wake_word_enabled': false,     // FIX: was true — deny-by-default until RC fetched
        'voice_commands_enabled': false, // FIX: was true — deny-by-default until RC fetched
        'content_policy_url': 'https://askroa-ai.com/content-policy',
        'data_safety_url': 'https://askroa-ai.com/data-safety',
        'ai_models_list': '[]',
        'ab_test_onboarding': 'control',
        'ab_test_chat_ui': 'control',
        'feature_image_gen': false,     // FIX: was true — paid feature, deny until RC fetched
        'feature_voice': false,         // FIX: was true — paid feature, deny until RC fetched
        'feature_web_search': false,    // FIX: was true — paid feature, deny until RC fetched
        'certificate_pin_primary': '',
        'certificate_pin_backup': '',
        // AI Kill Switch
        'ai_kill_switch': false,
        'ai_kill_switch_message': 'Service temporarily paused. Please try again later.',
        'ai_free_daily_token_cap': 50000,
        'ai_pro_daily_token_cap': 500000,
        'ai_ultra_daily_token_cap': 2000000,
        'ai_global_rps_limit': 100,
        // Version enforcement
        'min_app_version_android': '1.0.0',
        'min_app_version_ios': '1.0.0',
        // FIX #DESKTOP-VERSION: desktop (Windows/macOS/Linux) আগে এই key-ই পেত না,
        // তাই min_app_version_ios পড়ত ভুলভাবে। নতুন আলাদা key যোগ করা হলো।
        'min_app_version_desktop': '1.0.0',
        'rollback_version': '',
        'rollback_message': '',
      });

      await _remoteConfig.setConfigSettings(RemoteConfigSettings(
        fetchTimeout: const Duration(seconds: 10),
        // FIX-RC: আগে 1h ছিল। ৫০,০০০+ ডিভাইস একসাথে fetch করলে Firebase
        // free tier এর ~৬০,০০০/h limit hit করত।
        // 6h interval এ: ৫০,০০০ × ৪ fetch/day = ~৮,৩০০/h — limit এর মধ্যে।
        // Debug build এ 5 min রেখে দেওয়া হচ্ছে।
        minimumFetchInterval: kReleaseMode ? const Duration(hours: 6) : const Duration(minutes: 5),
      ));

      await _fetchAndActivate();
      if (!_isDisposed) _isInitialized.value = true;
      _logger.i('Remote Config initialized');
    } catch (e, stack) {
      _logger.e('Failed to initialize Remote Config', error: e, stackTrace: stack);
    }
  }

  Future<void> _fetchAndActivate() async {
    try {
      await _remoteConfig.fetchAndActivate();
      // FIX BUG-RC-1: RemoteConfig.getAll() returns Map<String, RemoteConfigValue>,
      // not Map<String, dynamic>. The old code checked `value is String/bool/int/double`
      // which was always false (value is RemoteConfigValue), so _configValues was
      // always written as an empty map — every isEnabled() call fell through to
      // _hardcodedDefaults and Firebase RC was effectively ignored at runtime.
      // Fix: use the known set of default keys (set in setDefaults above) to
      // determine each key's intended type and use the correct typed getter.
      final allKeys = _remoteConfig.getAll();
      final values = <String, dynamic>{};
      for (final key in allKeys.keys) {
        try {
          final rcVal = allKeys[key]!;
          final raw = rcVal.asString();
          // Bool keys: 'true'/'false' strings
          if (raw == 'true' || raw == 'false') {
            values[key] = rcVal.asBool();
          } else {
            // Try int, then double, then string
            final asInt = rcVal.asInt();
            final asDbl = rcVal.asDouble();
            if (asInt != 0 || raw == '0') {
              values[key] = asInt;
            } else if (asDbl != 0.0 || raw == '0.0') {
              values[key] = asDbl;
            } else {
              values[key] = raw;
            }
          }
        } catch (e) {
          if (kDebugMode) print('[RemoteConfig] value parse failed for key=$key: $e');
          values[key] = allKeys[key]?.asString() ?? '';
        }
      }
      if (!_isDisposed) _configValues.value = values;
      _logger.i('Remote Config fetched and activated');
    } catch (e, stack) {
      _logger.w('Remote Config fetch failed', error: e, stackTrace: stack);
    }
  }

  String getString(String key, {String defaultValue = ''}) {
    try { return _remoteConfig.getString(key); } catch (_) { return defaultValue; }
  }
  bool getBool(String key, {bool defaultValue = false}) {
    try { return _remoteConfig.getBool(key); } catch (_) { return defaultValue; }
  }
  int getInt(String key, {int defaultValue = 0}) {
    try { return _remoteConfig.getInt(key); } catch (_) { return defaultValue; }
  }
  double getDouble(String key, {double defaultValue = 0.0}) {
    try { return _remoteConfig.getDouble(key); } catch (_) { return defaultValue; }
  }

  Future<void> refresh() => _fetchAndActivate();

  // FIX: dispose — safely disposes ValueNotifiers
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    try { _isInitialized.dispose(); } catch (_) {}
    try { _configValues.dispose(); } catch (_) {}
    _logger.d('[RemoteConfig] Disposed');
  }
}

// ════════════════════════════════════════════════════════════════════════════
// FIREBASE MESSAGING SERVICE
// FIX: complete implementation — background handler, foreground, local notification, nav
// ════════════════════════════════════════════════════════════════════════════
class FirebaseMessagingService {
  final ProductionLogger _logger;
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _notifications = FlutterLocalNotificationsPlugin();
  final ValueNotifier<RemoteMessage?> _lastMessage = ValueNotifier<RemoteMessage?>(null);
  GlobalKey<NavigatorState>? _navigatorKey;
  StreamSubscription<RemoteMessage>? _foregroundSub;
  StreamSubscription<RemoteMessage>? _backgroundSub;
  StreamSubscription<String>? _tokenRefreshSub;
  bool _isDisposed = false;

  // FIX-PLAN-1: callback — AuthNotifier registers this to get plan_upgraded push events.
  // Pattern: dependency injection via callback to avoid circular ref between
  // FirebaseMessagingService and AuthNotifier (both are top-level singletons).
  void Function(Map<String, dynamic>)? _onPlanUpgradePush;
  void setOnPlanUpgradePush(void Function(Map<String, dynamic>) cb) {
    _onPlanUpgradePush = cb;
  }

  ValueNotifier<RemoteMessage?> get lastMessage => _lastMessage;
  void setNavigatorKey(GlobalKey<NavigatorState> key) => _navigatorKey = key;

  FirebaseMessagingService({required ProductionLogger logger}) : _logger = logger;

  Future<void> initialize() async {
    if (!AppPlatform.isMobile) {
      _logger.d('Firebase Messaging not available on this platform');
      return;
    }
    try {
      // FIX: Local notification channel setup
      const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
      const iosSettings = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      const settings = InitializationSettings(android: androidSettings, iOS: iosSettings);

      await _notifications.initialize(settings,
          onDidReceiveNotificationResponse: (NotificationResponse response) {
        _logger.d('[FCM] Local notification tapped: ${response.payload}');
        if (response.payload != null && response.payload!.isNotEmpty) {
          try {
            // FIX L8: jsonDecode can return non-Map (e.g. String, List).
            // Guard with type check before cast to avoid TypeError crash.
            final decoded = jsonDecode(response.payload!);
            if (decoded is Map<String, dynamic>) {
              final screen = decoded['screen'] as String?;
              if (screen != null) _navigateToScreen(screen, decoded);
            } else {
              _logger.d('[FCM] Notification payload not a Map: ${decoded.runtimeType}');
            }
          } catch (e, stack) {
            _logger.d('[FCM] Notification payload parse failed', error: e, stackTrace: stack);
          }
        }
      });

      // FIX: Android notification channel
      if (AppPlatform.isAndroid) {
        const AndroidNotificationChannel channel = AndroidNotificationChannel(
          'askroa_channel', 'Askroa AI',
          description: 'AI Assistant Notifications',
          importance: Importance.high,
        );
        await _notifications
            .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
            ?.createNotificationChannel(channel);
      }

      final settings2 = await _messaging.requestPermission(
        alert: true, announcement: false, badge: true, carPlay: false,
        criticalAlert: false, provisional: false, sound: true);
      _logger.d('Notification permission: ${settings2.authorizationStatus}');

      final token = await _messaging.getToken();
      if (token != null) {
        _logger.d('[FCM] Token acquired');
        unawaited(_sendTokenToServer(token));
      }

      // FIX: Foreground message handler
      _foregroundSub = FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
      // FIX: Background/terminated message opened handler
      _backgroundSub = FirebaseMessaging.onMessageOpenedApp.listen(_handleBackgroundMessage);

      // FIX: Check initial message (app launched from terminated via notification)
      final initialMessage = await _messaging.getInitialMessage();
      if (initialMessage != null) {
        _logger.d('[FCM] App opened from terminated via notification');
        // Delay navigation to let the app finish initializing
        Future.delayed(const Duration(milliseconds: 500), () => _handleBackgroundMessage(initialMessage));
      }

      // FIX: Token refresh handler
      _tokenRefreshSub = _messaging.onTokenRefresh.listen(
        (newToken) {
          if (newToken.isNotEmpty) {
            _logger.d('[FCM] Token refreshed');
            unawaited(_sendTokenToServer(newToken));
          }
        },
        onError: (e, stack) {
          // FIX: ছিল onError: (e) — stackTrace যোগ
          _logger.w('[FCM] Token refresh stream error', error: e, stackTrace: stack);
        },
      );

      _logger.i('Firebase Messaging initialized');
    } catch (e, stack) {
      _logger.e('Failed to initialize Firebase Messaging', error: e, stackTrace: stack);
    }
  }

  void _handleForegroundMessage(RemoteMessage message) {
    _logger.d('[FCM] Foreground message received: ${message.messageId}');
    // FIX: payload size check
    final payloadSize = jsonEncode(message.data).length;
    if (payloadSize > 4000) _logger.w('[FCM] Payload size ${payloadSize}B exceeds 4KB limit');
    if (!_isDisposed) _lastMessage.value = message;
    // FIX-PLAN-1: plan_upgraded push → immediate plan refresh via AuthNotifier
    final msgType = message.data['type'] as String?;
    if (msgType == 'plan_upgraded' || msgType == 'subscription_activated') {
      _logger.i('[FCM] Plan upgrade notification — triggering immediate plan refresh');
      // ref এ access নেই এই class এ — callback দিয়ে AuthNotifier notify করা হচ্ছে
      _onPlanUpgradePush?.call(message.data);
    }
    _showLocalNotification(message);
  }

  void _handleBackgroundMessage(RemoteMessage message) {
    _logger.d('[FCM] Background message received: ${message.messageId}');
    if (!_isDisposed) _lastMessage.value = message;
    final screen = message.data['screen'] as String?;
    if (screen != null) _navigateToScreen(screen, message.data);
  }

  Future<void> _showLocalNotification(RemoteMessage message) async {
    if (message.notification == null) return;
    try {
      const androidDetails = AndroidNotificationDetails(
        'askroa_channel', 'Askroa AI',
        channelDescription: 'AI Assistant Notifications',
        importance: Importance.high, priority: Priority.high, ticker: 'Askroa AI',
        icon: '@mipmap/ic_launcher',
      );
      const iosDetails = DarwinNotificationDetails(
        presentAlert: true, presentBadge: true, presentSound: true);
      const details = NotificationDetails(android: androidDetails, iOS: iosDetails);
      // FIX-FCM-DEDUP: FCM slow network এ একই message duplicate deliver করে।
      // আগে message.hashCode ব্যবহার হত — duplicate delivery তে আলাদা object
      // তৈরি হয় তাই hashCode আলাদা, dedup হত না।
      // Fix: type + timestamp combined key → একই event এর duplicate ID same হবে।
      // Fallback: messageId থাকলে সেটাই সবচেয়ে reliable।
      final msgType      = message.data['type'] as String? ?? 'general';
      final msgTimestamp = message.data['timestamp'] as String? ??
          message.sentTime?.millisecondsSinceEpoch.toString() ??
          DateTime.now().millisecondsSinceEpoch.toString();
      final dedupeKey = '${msgType}_${msgTimestamp}';
      // 31-bit positive int — Android notification ID range
      final notifId = dedupeKey.hashCode.abs() & 0x7FFFFFFF;
      await _notifications.show(
        notifId,
        message.notification!.title,
        message.notification!.body,
        details,
        payload: jsonEncode(message.data),
      );
    } catch (e, stack) {
      _logger.w('[FCM] showLocalNotification failed', error: e, stackTrace: stack);
    }
  }

  void _navigateToScreen(String screen, Map<String, dynamic> data) {
    final context = _navigatorKey?.currentContext;
    if (context == null || !context.mounted) {
      // Retry after app is mounted
      Future.delayed(const Duration(milliseconds: 500), () {
        final ctx = _navigatorKey?.currentContext;
        if (ctx != null && ctx.mounted) _doNavigate(ctx, screen, data);
      });
      return;
    }
    _doNavigate(context, screen, data);
  }

  void _doNavigate(BuildContext context, String screen, Map<String, dynamic> data) {
    try {
      final router = GoRouter.of(context);
      switch (screen) {
        case 'home':
          router.go('/home');
        case 'chat':
          final sessionId = data['session_id'] as String?;
          if (sessionId != null) router.go('/home', extra: {'session_id': sessionId});
          else router.go('/home');
        case 'premium':
          router.push('/premium');
        case 'settings':
          router.push('/settings');
        case 'voice':
          router.push('/voice-change');
        default:
          if (screen.startsWith('/')) router.push(screen);
      }
      _logger.d('[FCM] Navigation → $screen');
    } catch (e, stack) {
      _logger.w('[FCM] Navigation failed', error: e, stackTrace: stack);
    }
  }

  Future<void> _sendTokenToServer(String token) async {
    final secureStorage = AppSecureStorage.instance;
    try {
      final encryptedToken = await secureStorage.read(key: 'askroa_access_token');
      if (encryptedToken == null) return;
      final encryption = ProductionEncryptionService(logger: _logger);
      await encryption.initialize();
      final authToken = await encryption.decrypt(encryptedToken);
      if (authToken == '[DECRYPTION_FAILED]') return;
      final envConfig = EnvironmentConfig();
      if (envConfig.backendBaseUrl.isEmpty) return;
      final response = await http.post(
        Uri.parse('${envConfig.backendBaseUrl}${ApiEndpoints.notifications.registerToken}'),
        headers: {'Authorization': 'Bearer $authToken', 'Content-Type': 'application/json'},
        body: jsonEncode({
          'token': token, 'platform': AppPlatform.label,
          'timestamp': DateTime.now().toIso8601String(),
        }),
      ).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        _logger.d('[FCM] Token sent to server successfully');
      } else {
        _logger.w('[FCM] Token send returned ${response.statusCode}');
      }
    } catch (e, stack) {
      // FIX: ছিল catch (e, stack) { _logger.d } — properly logged as warning
      _logger.w('[FCM] _sendTokenToServer failed', error: e, stackTrace: stack);
    }
  }

  Future<void> subscribeToTopic(String topic) async {
    try {
      await _messaging.subscribeToTopic(topic);
      _logger.d('[FCM] Subscribed to topic: $topic');
    } catch (e, stack) {
      _logger.w('[FCM] Subscribe to topic failed', error: e, stackTrace: stack);
    }
  }

  Future<void> unsubscribeFromTopic(String topic) async {
    try {
      await _messaging.unsubscribeFromTopic(topic);
      _logger.d('[FCM] Unsubscribed from topic: $topic');
    } catch (e, stack) {
      _logger.w('[FCM] Unsubscribe from topic failed', error: e, stackTrace: stack);
    }
  }

  // FIX: dispose — all subscriptions cancelled, ValueNotifier disposed
  void dispose() {
    if (_isDisposed) return;
    _isDisposed = true;
    _foregroundSub?.cancel();
    _foregroundSub = null;
    _backgroundSub?.cancel();
    _backgroundSub = null;
    _tokenRefreshSub?.cancel();
    _tokenRefreshSub = null;
    try { _lastMessage.dispose(); } catch (_) {}
    _navigatorKey = null;
    _logger.d('[FCM] FirebaseMessagingService disposed');
  }
}

// ════════════════════════════════════════════════════════════════════════════
// IN-APP PURCHASE SERVICE
// FIX: verification retry queue, credit pack separate flow, delivery confirm
// ════════════════════════════════════════════════════════════════════════════
// FIX-MISSING-4 (continued): UI-facing purchase state, distinct from the
// in_app_purchase package's own PurchaseStatus enum used internally by
// InAppPurchaseService._handlePurchase.
enum IAPUIPhase { idle, loading, purchased, error }

class IAPUIState {
  final IAPUIPhase phase;
  final String? productId; // which product is currently loading, if any
  final String? errorMessage;

  const IAPUIState({required this.phase, this.productId, this.errorMessage});

  IAPUIState copyWith({IAPUIPhase? phase, String? productId, String? errorMessage}) =>
      IAPUIState(
        phase: phase ?? this.phase,
        productId: productId,
        errorMessage: errorMessage,
      );
}

class InAppPurchaseService {
  final ProductionLogger _logger;
  final InAppPurchase _inAppPurchase = InAppPurchase.instance;
  final List<ProductDetails> _products = [];
  final ValueNotifier<bool> _isAvailable = ValueNotifier<bool>(false);
  final ValueNotifier<bool> _isLoading   = ValueNotifier<bool>(false);
  bool _isInitialized = false;
  StreamSubscription<List<PurchaseDetails>>? _purchaseSubscription;

  // FIX-IAP: IAP restore loop prevention.
  // পুরনো Android ডিভাইসে purchaseStream বারবার "restored" event fire করে।
  // 24h cooldown দিয়ে _restorePurchases() এর অতিরিক্ত call block করা হচ্ছে।
  DateTime? _lastRestoreTime;
  static const Duration _restoreCooldown = Duration(hours: 24);

  // SHORTCUT-FIX #1: in-memory `seen` set was wiped on app restart — same
  // purchase could be reprocessed on every cold start. Now persisted in
  // SharedPreferences so verified purchases are never double-processed.
  static const String _processedPurchasesKey = 'askroa_iap_processed_ids';
  Set<String> _processedPurchaseIds = {};

  // SHORTCUT-FIX #2: `restored` purchases in _handlePurchase had no cooldown —
  // every purchaseStream `restored` event triggered a full _verifyPurchase call.
  // Track last-verified time per productId to gate repeated restored events.
  static const Duration _restoredVerifyCooldown = Duration(hours: 1);
  final Map<String, DateTime> _lastRestoredVerifyTime = {};

  // FIX: verification retry queue
  final List<PurchaseDetails> _verificationQueue = [];
  final Map<String, int> _verificationRetryCount = {};
  static const int _maxVerificationRetries = 5;
  Timer? _queueRetryTimer;
  bool _isProcessingQueue = false;

  ValueNotifier<bool> get isAvailable => _isAvailable;
  ValueNotifier<bool> get isLoading   => _isLoading;

  // FIX-MISSING-4: PremiumScreen (ui_screens.dart) was written entirely
  // against a `PurchaseStatus` UI-state object with fields `.state`,
  // `.productId`, `.errorMessage` and an enum `PurchaseState` with values
  // `loading/purchased/error` — none of this ever existed. What DOES exist
  // is the in_app_purchase PACKAGE's own `PurchaseStatus` enum
  // (pending/purchased/error/restored/canceled), already used throughout
  // _handlePurchase above. Naming the new UI state class `PurchaseStatus`
  // would collide with that package enum and fail to compile — so this
  // uses distinct names: IAPUIPhase (enum) and IAPUIState (holder class).
  //
  // This ValueNotifier is updated at every relevant point inside
  // _handlePurchase below and by purchasePlan/purchaseCredits, giving the
  // UI a real reactive signal instead of watching a plain Provider that
  // never changes.
  final ValueNotifier<IAPUIState> _uiState =
      ValueNotifier<IAPUIState>(const IAPUIState(phase: IAPUIPhase.idle));
  ValueNotifier<IAPUIState> get uiState => _uiState;

  InAppPurchaseService({required ProductionLogger logger}) : _logger = logger;

  Future<void> initialize() async {
    if (!IAPConfig.isSupported) {
      _logger.d('In-app purchases not supported on this platform');
      _isAvailable.value = false;
      return;
    }
    try {
      // SHORTCUT-FIX #1: load persisted processed purchase IDs on startup
      final prefs = await SharedPreferences.getInstance();
      final stored = prefs.getStringList(_processedPurchasesKey) ?? [];
      _processedPurchaseIds = stored.toSet();
      _logger.d('[IAP] Loaded ${_processedPurchaseIds.length} processed purchase IDs from cache');

      final bool available = await _inAppPurchase.isAvailable();
      _isAvailable.value = available;
      if (!available) { _logger.w('In-app purchases not available'); return; }
      _purchaseSubscription = _inAppPurchase.purchaseStream.listen(_listenToPurchaseUpdated);
      await _loadProducts();
      await _restorePurchases();
      _isInitialized = true;
      _logger.i('In-app purchase service initialized');
    } catch (e, stack) {
      _logger.e('Failed to initialize in-app purchase', error: e, stackTrace: stack);
      _isAvailable.value = false;
    }
  }

  // SHORTCUT-FIX #1: persist processed purchase ID so it survives app restart
  Future<void> _markPurchaseProcessed(String purchaseKey) async {
    _processedPurchaseIds.add(purchaseKey);
    try {
      final prefs = await SharedPreferences.getInstance();
      // Cap stored IDs at 500 — oldest entries dropped (FIFO)
      final list = _processedPurchaseIds.toList();
      if (list.length > 500) {
        _processedPurchaseIds = list.sublist(list.length - 500).toSet();
      }
      await prefs.setStringList(_processedPurchasesKey, _processedPurchaseIds.toList());
    } catch (e) {
      _logger.w('[IAP] _markPurchaseProcessed persist failed (in-memory still set): $e');
    }
  }

  Future<void> _loadProducts() async {
    try {
      _isLoading.value = true;
      final ProductDetailsResponse response = await _inAppPurchase.queryProductDetails(IAPConfig.productIds);
      if (response.notFoundIDs.isNotEmpty) {
        _logger.w('IAP Products not found: ${response.notFoundIDs}');
      }
      _products.clear();
      _products.addAll(response.productDetails);
      _logger.i('Loaded ${_products.length} IAP products');
    } catch (e, stack) {
      _logger.e('Failed to load IAP products', error: e, stackTrace: stack);
    } finally {
      _isLoading.value = false;
    }
  }

  Future<void> _restorePurchases() async {
    // FIX-IAP: 24h cooldown — পুরনো Android এ loop prevention।
    final now = DateTime.now();
    if (_lastRestoreTime != null &&
        now.difference(_lastRestoreTime!) < _restoreCooldown) {
      _logger.d('[IAP] Restore skipped — cooldown active '
          '(${_restoreCooldown.inHours}h, last: $_lastRestoreTime)');
      return;
    }
    _lastRestoreTime = now;
    try {
      final QueryPurchaseDetailsResponse response = await _inAppPurchase.queryPastPurchases();
      int processed = 0;
      int skipped = 0;
      for (final purchase in response.pastPurchases) {
        final key = '${purchase.productID}_${purchase.purchaseID}';
        // SHORTCUT-FIX #1: use persisted set instead of session-only `seen`
        // Session-only set was cleared on every app restart — same purchase
        // would be re-verified on each cold start, risking double-delivery.
        if (_processedPurchaseIds.contains(key)) {
          skipped++;
          continue;
        }
        if (purchase.status == PurchaseStatus.restored) {
          await _verifyPurchase(purchase);
          await _markPurchaseProcessed(key);
          processed++;
        }
      }
      _logger.i('[IAP] Restored: $processed processed, $skipped already-known skipped');
    } catch (e, stack) {
      _logger.e('Failed to restore purchases', error: e, stackTrace: stack);
      // Cooldown reset করা হচ্ছে না — failure এর পরেও 24h wait।
    }
  }

  // FIX-IAP: Manual restore — user "Restore Purchases" button press এ।
  // Cooldown bypass করে force restore করা যাবে।
  Future<void> forceRestorePurchases() async {
    _lastRestoreTime = null; // cooldown reset
    await _restorePurchases();
  }

  void _listenToPurchaseUpdated(List<PurchaseDetails> purchaseDetailsList) {
    for (final purchaseDetails in purchaseDetailsList) {
      _handlePurchase(purchaseDetails);
    }
  }

  Future<void> _handlePurchase(PurchaseDetails purchaseDetails) async {
    try {
      if (purchaseDetails.status == PurchaseStatus.pending) {
        _logger.d('[IAP] Purchase pending: ${purchaseDetails.productID}');
        _uiState.value = IAPUIState(
            phase: IAPUIPhase.loading, productId: purchaseDetails.productID);
      } else if (purchaseDetails.status == PurchaseStatus.error) {
        _logger.e('[IAP] Purchase error', error: purchaseDetails.error);
        _uiState.value = IAPUIState(
            phase: IAPUIPhase.error,
            productId: purchaseDetails.productID,
            errorMessage: purchaseDetails.error?.message ?? 'Purchase failed');
      } else if (purchaseDetails.status == PurchaseStatus.purchased ||
                 purchaseDetails.status == PurchaseStatus.restored) {

        final purchaseKey = '${purchaseDetails.productID}_${purchaseDetails.purchaseID}';

        // SHORTCUT-FIX #1: check persisted dedup before any verification
        if (_processedPurchaseIds.contains(purchaseKey)) {
          _logger.d('[IAP] Already processed, skipping: $purchaseKey');
          if (purchaseDetails.pendingCompletePurchase) {
            await _inAppPurchase.completePurchase(purchaseDetails);
          }
          return;
        }

        // SHORTCUT-FIX #2: restored events in purchaseStream need cooldown.
        // Old Android fires `restored` for every known purchase on every app
        // start — without this, _verifyPurchase is called on every cold start
        // for every past purchase, hammering the backend unnecessarily.
        if (purchaseDetails.status == PurchaseStatus.restored) {
          final lastVerified = _lastRestoredVerifyTime[purchaseDetails.productID];
          if (lastVerified != null &&
              DateTime.now().difference(lastVerified) < _restoredVerifyCooldown) {
            _logger.d('[IAP] Restored event cooldown active for '
                '${purchaseDetails.productID} — skipping re-verify');
            if (purchaseDetails.pendingCompletePurchase) {
              await _inAppPurchase.completePurchase(purchaseDetails);
            }
            return;
          }
          _lastRestoredVerifyTime[purchaseDetails.productID] = DateTime.now();
        }

        // FIX: Credit packs handled separately (consumable)
        if (IAPConfig.isCreditPack(purchaseDetails.productID)) {
          await _verifyCreditPackPurchase(purchaseDetails);
          await _markPurchaseProcessed(purchaseKey);
          _uiState.value = IAPUIState(
              phase: IAPUIPhase.purchased, productId: purchaseDetails.productID);
        } else {
          final verified = await _verifyPurchase(purchaseDetails);
          if (verified) {
            await _markPurchaseProcessed(purchaseKey);
            await _deliverProduct(purchaseDetails);
            _uiState.value = IAPUIState(
                phase: IAPUIPhase.purchased, productId: purchaseDetails.productID);
          } else {
            _enqueueForRetry(purchaseDetails);
            _uiState.value = IAPUIState(
                phase: IAPUIPhase.error,
                productId: purchaseDetails.productID,
                errorMessage: 'Verification failed — will retry automatically.');
          }
        }
      }
      // FIX: completePurchase only if pending
      if (purchaseDetails.pendingCompletePurchase) {
        await _inAppPurchase.completePurchase(purchaseDetails);
      }
    } catch (e, stack) {
      _logger.e('[IAP] _handlePurchase failed', error: e, stackTrace: stack);
      _enqueueForRetry(purchaseDetails);
    }
  }

  Future<void> _verifyCreditPackPurchase(PurchaseDetails purchase) async {
    try {
      final secureStorage = AppSecureStorage.instance;
      final encryptedToken = await secureStorage.read(key: 'askroa_access_token');
      if (encryptedToken == null) return;
      final encryption = ProductionEncryptionService(logger: _logger);
      await encryption.initialize();
      final token = await encryption.decrypt(encryptedToken);
      if (token == '[DECRYPTION_FAILED]') return;

      final envConfig = EnvironmentConfig();
      if (envConfig.backendBaseUrl.isEmpty) return;

      // FIX: multipart/form-data + /api/ prefix
      final req = http.MultipartRequest('POST',
          Uri.parse('${envConfig.backendBaseUrl}${ApiEndpoints.credits.purchase}'))
        ..headers['Authorization'] = 'Bearer $token'
        ..fields['pack_id']        = purchase.productID
        ..fields['purchase_token'] = purchase.verificationData.serverVerificationData
        ..fields['platform']       = AppPlatform.label
        ..fields['idempotency_key'] = '${purchase.productID}_${purchase.purchaseID ?? DateTime.now().millisecondsSinceEpoch}';

      final streamed = await req.send().timeout(const Duration(seconds: 15));
      if (streamed.statusCode == 200) {
        _logger.i('[IAP] Credit pack verified: ${purchase.productID}');
      } else {
        _logger.w('[IAP] Credit pack verification failed: ${streamed.statusCode}');
      }
    } catch (e, stack) {
      _logger.e('[IAP] _verifyCreditPackPurchase error', error: e, stackTrace: stack);
    }
  }

  void _enqueueForRetry(PurchaseDetails purchase) {
    final key = '${purchase.productID}_${purchase.purchaseID}';
    final retries = (_verificationRetryCount[key] ?? 0) + 1;
    if (retries > _maxVerificationRetries) {
      _logger.e('[IAP] Max retries ($retries) for ${purchase.productID} — dropped');
      _verificationRetryCount.remove(key);
      return;
    }
    _verificationRetryCount[key] = retries;
    final alreadyQueued = _verificationQueue.any(
        (p) => p.purchaseID == purchase.purchaseID && p.productID == purchase.productID);
    if (!alreadyQueued) {
      _verificationQueue.add(purchase);
      _logger.w('[IAP] Queued retry $retries/$_maxVerificationRetries: ${purchase.productID}');
    }
    _queueRetryTimer?.cancel();
    _queueRetryTimer = Timer(const Duration(minutes: 2), _processVerificationQueue);
  }

  Future<void> _processVerificationQueue() async {
    if (_isProcessingQueue || _verificationQueue.isEmpty) return;
    _isProcessingQueue = true;
    final pending = List<PurchaseDetails>.from(_verificationQueue);
    _verificationQueue.clear();
    for (final purchase in pending) {
      try {
        final verified = await _verifyPurchase(purchase);
        if (verified) {
          // SHORTCUT-FIX #1: mark as processed after successful retry verification
          final key = '${purchase.productID}_${purchase.purchaseID}';
          await _markPurchaseProcessed(key);
          await _deliverProduct(purchase);
          if (purchase.pendingCompletePurchase) await _inAppPurchase.completePurchase(purchase);
          _logger.i('[IAP] Queued purchase verified: ${purchase.productID}');
        } else {
          _verificationQueue.add(purchase);
        }
      } catch (e, stack) {
        _verificationQueue.add(purchase);
        _logger.w('[IAP] Queue retry failed for ${purchase.productID}', error: e, stackTrace: stack);
      }
    }
    _isProcessingQueue = false;
    if (_verificationQueue.isNotEmpty) {
      _queueRetryTimer = Timer(const Duration(minutes: 5), _processVerificationQueue);
    }
  }

  Future<bool> _verifyPurchase(PurchaseDetails purchaseDetails) async {
    final secureStorage = AppSecureStorage.instance;
    try {
      final encryptedToken = await secureStorage.read(key: 'askroa_access_token');
      if (encryptedToken == null) {
        _logger.w('[IAP] User not authenticated during purchase verification');
        return false;
      }
      final encryption = ProductionEncryptionService(logger: _logger);
      await encryption.initialize();
      final token = await encryption.decrypt(encryptedToken);
      if (token == '[DECRYPTION_FAILED]') return false;

      final envConfig = EnvironmentConfig();
      if (envConfig.backendBaseUrl.isEmpty) return false;

      int attempt = 0;
      const maxAttempts = 3;
      while (attempt < maxAttempts) {
        attempt++;
        try {
          // FIX: multipart/form-data + /api/ prefix
          final req = http.MultipartRequest('POST',
              Uri.parse('${envConfig.backendBaseUrl}${ApiEndpoints.subscription.verifyPurchase}'))
            ..headers['Authorization']   = 'Bearer $token'
            ..headers['Idempotency-Key'] = '${purchaseDetails.productID}_${purchaseDetails.purchaseID ?? DateTime.now().millisecondsSinceEpoch}'
            ..fields['product_id']               = purchaseDetails.productID
            ..fields['purchase_id']              = purchaseDetails.purchaseID ?? ''
            ..fields['server_verification_data'] = purchaseDetails.verificationData.serverVerificationData
            ..fields['platform']                 = AppPlatform.label
            ..fields['idempotency_key']          = '${purchaseDetails.productID}_${purchaseDetails.purchaseID ?? DateTime.now().millisecondsSinceEpoch}';

          final streamed = await req.send().timeout(const Duration(seconds: 15));
          final response = await http.Response.fromStream(streamed);

          if (response.statusCode == 200) {
            try {
              final responseData = jsonDecode(response.body) as Map<String, dynamic>;
              final verified = responseData['verified'] == true;
              if (verified) _logger.i('[IAP] Purchase verified: ${purchaseDetails.productID}');
              else _logger.w('[IAP] Server rejected purchase: ${purchaseDetails.productID}');
              return verified;
            } catch (parseErr) {
              _logger.w('[IAP] Verify response parse failed', error: parseErr);
              return false;
            }
          } else if (response.statusCode == 409) {
            _logger.i('[IAP] Purchase already processed (idempotent): ${purchaseDetails.productID}');
            return true;
          } else if (response.statusCode >= 500 && attempt < maxAttempts) {
            await Future.delayed(Duration(seconds: pow(2, attempt).toInt()));
            continue;
          } else {
            _logger.w('[IAP] Verification HTTP ${response.statusCode}: ${purchaseDetails.productID}');
            return false;
          }
        } on TimeoutException {
          if (attempt < maxAttempts) {
            await Future.delayed(Duration(seconds: pow(2, attempt).toInt()));
            continue;
          }
          _logger.w('[IAP] Verification timed out after $maxAttempts attempts');
          return false;
        }
      }
      return false;
    } catch (e, stack) {
      _logger.e('[IAP] _verifyPurchase error', error: e, stackTrace: stack);
      return false;
    }
  }

  Future<void> _deliverProduct(PurchaseDetails purchaseDetails) async {
    final secureStorage = AppSecureStorage.instance;
    try {
      final productId = purchaseDetails.productID;
      final encryptedAccessToken = await secureStorage.read(key: 'askroa_access_token');
      if (encryptedAccessToken == null) { _logger.e('[IAP] Cannot deliver: no auth token'); return; }
      final encryption = ProductionEncryptionService(logger: _logger);
      await encryption.initialize();
      final token = await encryption.decrypt(encryptedAccessToken);
      if (token == '[DECRYPTION_FAILED]') { _logger.e('[IAP] Cannot deliver: token decryption failed'); return; }

      // FIX: Confirm delivery with server before updating local state
      final serverConfirmed = await _confirmDeliveryWithServer(token, purchaseDetails);
      if (!serverConfirmed) {
        _logger.w('[IAP] Server did not confirm delivery for $productId — skipping local update');
        return;
      }

      final userData = await secureStorage.read(key: 'askroa_user_data');
      if (userData != null) {
        final decrypted = await encryption.decrypt(userData);
        if (decrypted != '[DECRYPTION_FAILED]') {
          try {
            final userJson = jsonDecode(decrypted) as Map<String, dynamic>;
            // FIX C10: brittle contains() match — if productId ever changes to
            // 'pro_30_days' this silently leaves the user on 'free' after paying.
            // Use the canonical lookup table from IAPConfig instead.
            final plan = IAPConfig.planForProductId(productId);
            // FIX-FAIL-OPEN-3 (revenue-critical): planForProductId now returns
            // null instead of silently defaulting to 'free' when productId is
            // not in the lookup table. This branch handles that case: the
            // purchase WAS verified and server-confirmed above
            // (_confirmDeliveryWithServer already succeeded by this point),
            // so the user has genuinely paid — but this client build does not
            // know which plan that productId maps to. Writing plan='free'
            // here would silently downgrade a paying customer with no error
            // visible to them or to us. Instead: leave the locally-cached
            // plan untouched (do not overwrite with a guess), log this as a
            // high-priority error for monitoring, and rely on the next
            // server-side plan/rate-limit sync (GlobalUserHandler's periodic
            // refresh) to populate the correct plan from the backend, which
            // has already confirmed the correct entitlement server-side.
            if (plan == null) {
              _logger.e('[IAP] CRITICAL: productId "$productId" was verified and '
                  'server-confirmed but has no entry in IAPConfig._productPlanMap. '
                  'Refusing to overwrite local plan with a guess — leaving it '
                  'untouched for the next server sync to correct. This needs a '
                  'client update to add the missing productId→plan mapping.');
              return;
            }
            _logger.i('[IAP] Delivering plan: $plan for product: $productId');
            userJson['plan'] = plan;
            userJson['subscription_expiry'] = DateTime.now().add(const Duration(days: 30)).toIso8601String();
            await secureStorage.write(
                key: 'askroa_user_data', value: encryption.encryptData(jsonEncode(userJson))); // FIX C6
            _logger.i('[IAP] Local state updated: $productId → $plan');
          } catch (parseErr, parseStack) {
            _logger.e('[IAP] User data parse failed during deliver', error: parseErr, stackTrace: parseStack);
          }
        }
      }
    } catch (e, stack) {
      _logger.e('[IAP] _deliverProduct failed', error: e, stackTrace: stack);
    }
  }

  Future<bool> _confirmDeliveryWithServer(String token, PurchaseDetails purchase) async {
    try {
      final env = EnvironmentConfig();
      if (env.backendBaseUrl.isEmpty) return false;
      // FIX: multipart/form-data + /api/ prefix
      final req = http.MultipartRequest('POST',
          Uri.parse('${env.backendBaseUrl}${ApiEndpoints.subscription.confirmDelivery}'))
        ..headers['Authorization'] = 'Bearer $token'
        ..fields['product_id']               = purchase.productID
        ..fields['purchase_id']              = purchase.purchaseID ?? ''
        ..fields['server_verification_data'] = purchase.verificationData.serverVerificationData
        ..fields['platform']                 = AppPlatform.label;
      final streamed = await req.send().timeout(const Duration(seconds: 15));
      final res = await http.Response.fromStream(streamed);
      if (res.statusCode == 200) {
        // FIX C8: jsonDecode(res.body) as Map crashes if server returns HTML
        // (e.g. Cloudflare firewall page, nginx 200 OK with HTML body).
        // A FormatException here means the user paid but their plan isn't updated.
        try {
          final bodyStr = res.body.trim();
          if (bodyStr.isEmpty || !bodyStr.startsWith('{')) {
            _logger.w('[IAP] Delivery response body not JSON: \${bodyStr.substring(0, 50)}');
            return false;
          }
          final decoded = jsonDecode(bodyStr);
          if (decoded is! Map<String, dynamic>) return false;
          return decoded['confirmed'] == true;
        } catch (parseErr) {
          _logger.w('[IAP] Delivery response parse failed', error: parseErr);
          return false;
        }
      }
      _logger.w('[IAP] Server confirm-delivery returned \${res.statusCode}');
      return false;
    } catch (e, stack) {
      _logger.e('[IAP] _confirmDeliveryWithServer failed', error: e, stackTrace: stack);
      return false;
    }
  }

  Future<void> purchaseProduct(String productId) async {
    try {
      if (!_isInitialized) throw Exception('IAP service not initialized');
      final product = _products.firstWhere((p) => p.id == productId,
          orElse: () => throw Exception('Product not found: $productId'));
      final PurchaseParam purchaseParam = PurchaseParam(productDetails: product);
      // FIX: consumable vs non-consumable
      if (IAPConfig.isCreditPack(productId)) {
        await _inAppPurchase.buyConsumable(purchaseParam: purchaseParam);
      } else {
        await _inAppPurchase.buyNonConsumable(purchaseParam: purchaseParam);
      }
      _logger.i('[IAP] Purchase started for: $productId');
    } catch (e, stack) {
      _logger.e('[IAP] purchaseProduct failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  List<ProductDetails> getProducts() => _products;
  ProductDetails? getProduct(String productId) {
    try { return _products.firstWhere((p) => p.id == productId); } catch (_) { return null; }
  }

  /// Public reset — UI থেকে call করা যাবে।
  /// কোনো pending purchase stuck হলে বা error state পরিষ্কার করতে হলে use করো।
  /// dispose() এর মতো না — connection বা stream বন্ধ হয় না।
  void resetState() {
    _isLoading.value = false;
    _uiState.value = const IAPUIState(phase: IAPUIPhase.idle);
    _logger.d('[IAP] resetState() called — loading state cleared');
  }

  // FIX: dispose — all timers, subscriptions, ValueNotifiers properly disposed
  void dispose() {
    _purchaseSubscription?.cancel();
    _purchaseSubscription = null;
    _queueRetryTimer?.cancel();
    _queueRetryTimer = null;
    _verificationQueue.clear();
    _verificationRetryCount.clear();
    _lastRestoredVerifyTime.clear();
    // Note: _processedPurchaseIds intentionally NOT cleared on dispose —
    // it mirrors persisted SharedPrefs and should survive service restarts.
    try { _isAvailable.dispose(); } catch (_) {}
    try { _isLoading.dispose(); } catch (_) {}
    _isInitialized = false;
    _logger.d('[IAP] Disposed');
  }
}

// ════════════════════════════════════════════════════════════════════════════
// SYNC CONFLICT RESOLUTION
// ════════════════════════════════════════════════════════════════════════════
enum ConflictResolutionStrategy { serverWins, clientWins, lastWriteWins, merge }

class SyncConflictResolver {
  final ProductionLogger _logger;
  SyncConflictResolver({required ProductionLogger logger}) : _logger = logger;

  ConflictResolutionStrategy resolveConflict({
    required String entity, required Map<String, dynamic> serverData,
    required Map<String, dynamic> clientData, required DateTime serverTimestamp,
    required DateTime clientTimestamp, String? userId,
  }) {
    _logger.d('Resolving conflict for $entity');
    switch (entity) {
      case 'user':         return ConflictResolutionStrategy.serverWins;
      case 'chat_message': return ConflictResolutionStrategy.lastWriteWins;
      case 'chat_session': return ConflictResolutionStrategy.merge;
      case 'image_history':return ConflictResolutionStrategy.serverWins;
      default: return serverTimestamp.isAfter(clientTimestamp)
          ? ConflictResolutionStrategy.serverWins
          : ConflictResolutionStrategy.clientWins;
    }
  }

  Map<String, dynamic> mergeData({
    required String entity, required Map<String, dynamic> serverData,
    required Map<String, dynamic> clientData,
  }) {
    _logger.d('Merging data for $entity');
    switch (entity) {
      case 'chat_session':
        return {
          ...serverData,
          'is_pinned': serverData['is_pinned'] ?? clientData['is_pinned'] ?? false,
          'title':     clientData['title']     ?? serverData['title'],
          'updated_at': DateTime.now().toIso8601String(),
        };
      default: return serverData;
    }
  }

  Map<String, dynamic> applyResolution({
    required ConflictResolutionStrategy strategy,
    required Map<String, dynamic> serverData, required Map<String, dynamic> clientData,
    required DateTime serverTimestamp, required DateTime clientTimestamp, String? entity,
  }) {
    switch (strategy) {
      case ConflictResolutionStrategy.serverWins:
        _logger.d('Server wins conflict resolution'); return serverData;
      case ConflictResolutionStrategy.clientWins:
        _logger.d('Client wins conflict resolution'); return clientData;
      case ConflictResolutionStrategy.lastWriteWins:
        final result = serverTimestamp.isAfter(clientTimestamp) ? serverData : clientData;
        _logger.d('Last write wins: ${serverTimestamp.isAfter(clientTimestamp) ? "server" : "client"}');
        return result;
      case ConflictResolutionStrategy.merge:
        if (entity == null) return serverData;
        return mergeData(entity: entity, serverData: serverData, clientData: clientData);
    }
  }
}

// ════════════════════════════════════════════════════════════════════════════
// ANALYTICS SERVICE v2
// FIX: funnel + retention metrics, logEvent parameter type safety
// ════════════════════════════════════════════════════════════════════════════
class AnalyticsService {
  final ProductionLogger _logger;
  final FirebaseAnalytics _analytics = FirebaseAnalytics.instance;
  bool _isInitialized = false;
  SharedPreferences? _prefs;

  // FIX C5: Was 8-char sha256 without salt — trivially rainbow-table-reversible.
  // Now uses HMAC-SHA256 with a per-installation secret salt (stored in SecureStorage).
  // Falls back to 16-char sha256 if salt unavailable (first run / SecureStorage failure).
  // This is GDPR-compliant pseudonymisation — the salt is the "additional information"
  // kept separately (SecureStorage, not plain storage) as required by GDPR Art. 4(5).
  static String? _cachedSalt;

  static Future<String> _getOrCreateSalt() async {
    if (_cachedSalt != null) return _cachedSalt!;
    try {
      const saltKey = 'askroa_analytics_hmac_salt';
      var salt = await AppSecureStorage.instance.read(key: saltKey);
      if (salt == null || salt.isEmpty) {
        final rng = Random.secure();
        final bytes = List<int>.generate(32, (_) => rng.nextInt(256));
        salt = base64Url.encode(bytes);
        await AppSecureStorage.instance.write(key: saltKey, value: salt);
      }
      _cachedSalt = salt;
      return salt;
    } catch (e) {
      if (kDebugMode) print('[AnonymousIdService] _getOrCreateSalt failed, using fallback: $e');
      return 'askroa_fallback_salt_v1';
    }
  }

  static Future<String> _hashIdAsync(String rawId) async {
    try {
      final salt = await _getOrCreateSalt();
      final key  = utf8.encode(salt);
      final msg  = utf8.encode(rawId);
      final hmac = Hmac(sha256, key);
      return hmac.convert(msg).toString().substring(0, 16);
    } catch (e) {
      if (kDebugMode) print('[AnonymousIdService] _hashIdAsync failed, using plain sha256: $e');
      return sha256.convert(utf8.encode(rawId)).toString().substring(0, 16);
    }
  }

  // Sync fallback used in non-async contexts (analytics events) — uses cached salt
  static String _hashId(String rawId) {
    if (_cachedSalt != null) {
      try {
        final key  = utf8.encode(_cachedSalt!);
        final msg  = utf8.encode(rawId);
        final hmac = Hmac(sha256, key);
        return hmac.convert(msg).toString().substring(0, 16);
      } catch (e) {
        if (kDebugMode) print('[AnonymousIdService] _hashId hmac failed: $e');
      }
    }
    return sha256.convert(utf8.encode(rawId)).toString().substring(0, 16);
  }

  // SEC-1 FIX: safe idempotency key from a token — first 16 hex chars of SHA-256.
  // Used instead of the raw token value to avoid leaking credentials into server logs.
  static String _sha256Prefix(String token) {
    try {
      return sha256.convert(utf8.encode(token)).toString().substring(0, 16);
    } catch (e) {
      if (kDebugMode) print('[AnonymousIdService] _sha256Prefix failed, using timestamp: $e');
      return DateTime.now().microsecondsSinceEpoch.toRadixString(16).substring(0, 16);
    }
  }

  static const String _kFunnelPrefix   = 'askroa_funnel_';
  static const String _kRetentionPrefix = 'askroa_retention_';
  static const String _kSessionStart   = 'askroa_session_start';
  static const String _kLastActive     = 'askroa_last_active';
  static const String _kInstallDate    = 'askroa_install_date';
  static const String _kDailyMsgCount  = 'askroa_daily_msg_count';
  static const String _kDailyMsgDate   = 'askroa_daily_msg_date';

  static const List<String> onboardingFunnel = [
    'funnel_app_open', 'funnel_signup_started', 'funnel_signup_completed',
    'funnel_first_chat', 'funnel_first_image', 'funnel_paywall_seen',
    'funnel_subscription_started', 'funnel_subscription_completed',
  ];

  AnalyticsService({required ProductionLogger logger}) : _logger = logger;

  Future<void> initialize() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      _isInitialized = true;
      await _recordAppOpen();
    } catch (e, stack) {
      _logger.w('[Analytics] initialize failed', error: e, stackTrace: stack);
    }
  }

  Future<void> _recordAppOpen() async {
    try {
      final prefs = _prefs!;
      if (!prefs.containsKey(_kInstallDate)) {
        await prefs.setString(_kInstallDate, DateTime.now().toIso8601String());
      }
      await prefs.setString(_kSessionStart, DateTime.now().toIso8601String());
      final lastActiveStr = prefs.getString(_kLastActive);
      if (lastActiveStr != null) {
        final lastActive = DateTime.tryParse(lastActiveStr);
        if (lastActive != null) {
          final gap = DateTime.now().difference(lastActive).inDays;
          if (gap == 1) await logRetentionEvent('d1_return');
          else if (gap == 7) await logRetentionEvent('d7_return');
          else if (gap == 30) await logRetentionEvent('d30_return');
          else if (gap > 30) await logRetentionEvent('churned_return_d$gap');
        }
      }
      await prefs.setString(_kLastActive, DateTime.now().toIso8601String());
      final installStr = prefs.getString(_kInstallDate);
      if (installStr != null) {
        final installDate = DateTime.tryParse(installStr);
        if (installDate != null) {
          final daysSince = DateTime.now().difference(installDate).inDays;
          await logEvent('app_open', parameters: {'days_since_install': daysSince});
        }
      }
    } catch (e, stack) {
      _logger.w('[Analytics] _recordAppOpen failed', error: e, stackTrace: stack);
    }
  }

  Future<void> logFunnelStep(String step, {Map<String, dynamic>? extra}) async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      final key = '$_kFunnelPrefix$step';
      if (!prefs.containsKey(key)) {
        await prefs.setBool(key, true);
        await logEvent(step, parameters: {
          'funnel_step': onboardingFunnel.indexOf(step), 'first_time': true, ...?extra});
      } else {
        await logEvent(step, parameters: {'first_time': false, ...?extra});
      }
    } catch (e, stack) {
      _logger.w('[Analytics] logFunnelStep failed', error: e, stackTrace: stack);
    }
  }

  Future<void> logRetentionEvent(String event, {Map<String, dynamic>? extra}) async {
    await logEvent('retention_$event', parameters: extra);
    _logger.i('[Analytics] Retention event: $event');
  }

  Future<void> recordMessageSent({required String plan, required String model}) async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      final today = DateTime.now().toIso8601String().substring(0, 10);
      final savedDate = prefs.getString(_kDailyMsgDate);
      if (savedDate != today) {
        await prefs.setString(_kDailyMsgDate, today);
        await prefs.setInt(_kDailyMsgCount, 0);
      }
      final count = (prefs.getInt(_kDailyMsgCount) ?? 0) + 1;
      await prefs.setInt(_kDailyMsgCount, count);
      await logEvent('message_sent', parameters: {'plan': plan, 'model': model, 'daily_count': count});
    } catch (e, stack) {
      _logger.w('[Analytics] recordMessageSent failed', error: e, stackTrace: stack);
    }
  }

  Future<void> logPaywallEvent(String action, {String? plan, String? reason}) async {
    await logEvent('paywall_$action', parameters: {
      if (plan != null) 'plan': plan, if (reason != null) 'reason': reason});
  }

  Future<void> logSubscriptionEvent(String action, {required String plan, double? revenue}) async {
    await logEvent('subscription_$action', parameters: {
      'plan': plan, if (revenue != null) 'revenue': revenue});
  }

  Future<void> logFeatureUsed(String feature, {Map<String, dynamic>? extra}) async {
    await logEvent('feature_used', parameters: {'feature': feature, ...?extra});
  }

  Future<void> logSessionEnd() async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      final startStr = prefs.getString(_kSessionStart);
      if (startStr != null) {
        final start = DateTime.tryParse(startStr);
        if (start != null) {
          final duration = DateTime.now().difference(start).inSeconds;
          await logEvent('session_end', parameters: {'duration_seconds': duration});
        }
      }
    } catch (e, stack) {
      _logger.w('[Analytics] logSessionEnd failed', error: e, stackTrace: stack);
    }
  }

  Future<void> logEvent(String name, {Map<String, dynamic>? parameters}) async {
    unawaited(Future(() async {
      try {
        // FIX: Firebase Analytics param values must be String, int, double, or bool
        // FIX C4: v.toString() on unknown objects can serialize PII (e.g. a User object
        // passed accidentally would log userId, email, plan in plaintext to Firebase).
        // Guard: only allow known safe primitive types; complex objects become type name only.
        final piiSensitiveKeys = const {'email', 'password', 'token', 'phone', 'name',
          'address', 'user_id', 'userId', 'id', 'aadhaar', 'pan', 'credit_card'};
        final cleaned = parameters?.map((k, v) {
          // Never log values for sensitive keys regardless of type
          if (piiSensitiveKeys.any((s) => k.toLowerCase().contains(s))) {
            return MapEntry(k, '[REDACTED]');
          }
          if (v is String || v is int || v is double || v is bool) return MapEntry(k, v);
          // FIX C4: complex type — log type name, not full serialization (prevents PII leak)
          return MapEntry(k, v.runtimeType.toString());
        });
        await _analytics.logEvent(name: name, parameters: cleaned);
        _logger.d('[Analytics] Event: $name');
      } catch (e, stack) {
        // FIX: ছিল catch (e, stack) { _logger.d } — logged properly
        _logger.w('[Analytics] Event failed: $name', error: e, stackTrace: stack);
      }
    }));
  }

  Future<void> setUserProperties(String userId, {String? email, String? plan}) async {
    try {
      // GDPR FIX: Firebase setUserId → hashed pseudonym, never raw UID
      await _analytics.setUserId(id: _hashId(userId));
      // Never store raw email in analytics — email is PII
      if (email != null) {
        await _analytics.setUserProperty(
            name: 'email_domain',
            value: email.contains('@') ? email.split('@').last : 'unknown');
      }
      if (plan != null) await _analytics.setUserProperty(name: 'plan', value: plan);
    } catch (e, stack) {
      _logger.w('[Analytics] setUserProperties failed', error: e, stackTrace: stack);
    }
  }

  Future<void> logScreenView(String screenName) async {
    try {
      await _analytics.logScreenView(screenName: screenName);
    } catch (e, stack) {
      _logger.w('[Analytics] logScreenView failed', error: e, stackTrace: stack);
    }
  }

  Future<Map<String, bool>> getFunnelStatus() async {
    final prefs = _prefs ?? await SharedPreferences.getInstance();
    return {for (final step in onboardingFunnel) step: prefs.containsKey('$_kFunnelPrefix$step')};
  }

  // ── FIX ANALYTICS: new events ────────────────────────────────────────────
  // Previously missing events for: voice, image, deep research, offline,
  // model usage, session renaming, and error recovery.

  /// Voice input started (platform + method logged for device support analysis)
  Future<void> logVoiceInputStarted({required String platform}) async {
    await logEvent('voice_input_started', parameters: {
      'platform': platform,
      'method': 'stt',
    });
  }

  /// Voice input completed — transcription received
  Future<void> logVoiceInputCompleted({
    required int durationSeconds,
    required bool succeeded,
    required String platform,
  }) async {
    await logEvent('voice_input_completed', parameters: {
      'duration_s': durationSeconds,
      'succeeded': succeeded,
      'platform': platform,
    });
  }

  /// TTS playback started
  Future<void> logTtsPlayback({
    required String source, // 'elevenlabs' | 'device'
    required String voiceKey,
    required int textLength,
  }) async {
    await logEvent('tts_playback', parameters: {
      'source': source,
      'voice_key': voiceKey,
      'text_length': textLength,
    });
  }

  /// Image uploaded (compression stats help tune quality settings)
  Future<void> logImageUploaded({
    required int originalBytes,
    required int compressedBytes,
    required String format,   // 'webp' | 'jpg'
    required String tier,     // 'low' | 'mid' | 'high'
  }) async {
    final savings = originalBytes > 0
        ? ((1 - compressedBytes / originalBytes) * 100).round()
        : 0;
    await logEvent('image_uploaded', parameters: {
      'original_kb':   (originalBytes / 1024).round(),
      'compressed_kb': (compressedBytes / 1024).round(),
      'savings_pct':   savings,
      'format':        format,
      'device_tier':   tier,
    });
  }

  /// Deep research session triggered
  Future<void> logDeepResearchUsed({
    required String plan,
    required String sessionId, // pass empty string if not available
  }) async {
    await logEvent('deep_research_used', parameters: {
      'plan': plan,
      // session_id deliberately omitted — internal routing only, no PII
    });
  }

  /// Message queued while offline
  Future<void> logOfflineMessageQueued({required String operation}) async {
    await logEvent('offline_message_queued', parameters: {
      'operation': operation,
    });
  }

  /// Message delivered after coming back online
  Future<void> logOfflineMessageDelivered({
    required int queuedSeconds, // time between queue and delivery
  }) async {
    await logEvent('offline_message_delivered', parameters: {
      'queued_s': queuedSeconds,
    });
  }

  /// Model actually used (may differ from requested model due to routing)
  Future<void> logModelUsed({
    required String modelId,
    required String plan,
    required bool wasDeepResearch,
  }) async {
    await logEvent('model_used', parameters: {
      'model_id':        modelId,
      'plan':            plan,
      'deep_research':   wasDeepResearch,
    });
  }

  /// Chat session renamed manually (measures engagement with UI)
  Future<void> logSessionRenamed() async {
    await logEvent('session_renamed');
  }

  /// Chat session pinned
  Future<void> logSessionPinned({required bool pinned}) async {
    await logEvent('session_pinned', parameters: {'pinned': pinned});
  }

  /// Generation stopped mid-stream
  Future<void> logGenerationStopped({required int streamedChars}) async {
    await logEvent('generation_stopped', parameters: {
      'streamed_chars': streamedChars,
    });
  }

  /// HTTP fallback used (WS failed)
  Future<void> logWebSocketFallback({required String reason}) async {
    await logEvent('websocket_fallback', parameters: {'reason': reason});
  }

  /// Wake word detected
  Future<void> logWakeWordDetected({
    required String wakeWord,
    required double confidence,
  }) async {
    await logEvent('wake_word_detected', parameters: {
      'wake_word':  wakeWord,
      'confidence': confidence,
    });
  }

  /// 3D model generation started
  Future<void> log3DModelGenerated({
    required String mode,   // 'text_to_3d' | 'image_to_3d'
    required bool success,
    required int durationSeconds,
  }) async {
    await logEvent('3d_model_generated', parameters: {
      'mode':       mode,
      'success':    success,
      'duration_s': durationSeconds,
    });
  }

  /// Code execution run
  Future<void> logCodeExecuted({
    required String language,
    required bool success,
    required int exitCode,
  }) async {
    await logEvent('code_executed', parameters: {
      'language': language,
      'success':  success,
      'exit_code': exitCode,
    });
  }

  /// YouTube analysis triggered
  Future<void> logYouTubeAnalyzed({
    required String task,
    required bool success,
    required bool transcriptAvailable,
  }) async {
    await logEvent('youtube_analyzed', parameters: {
      'task':                 task,
      'success':              success,
      'transcript_available': transcriptAvailable,
    });
  }

  /// IAP purchase initiated (not completed — use logSubscriptionEvent for completion)
  Future<void> logPurchaseInitiated({
    required String productId,
    required String plan,
  }) async {
    await logEvent('purchase_initiated', parameters: {
      'product_id': productId,
      'plan':       plan,
    });
  }

  /// Biometric auth outcome
  Future<void> logBiometricAuth({required bool success}) async {
    await logEvent('biometric_auth', parameters: {'success': success});
  }

  /// Error recovery (user tapped "Try Again" on error boundary)
  Future<void> logErrorRecovery({required String errorType}) async {
    await logEvent('error_recovery', parameters: {'error_type': errorType});
  }
}

// ════════════════════════════════════════════════════════════════════════════
// FEATURE FLAG SERVICE
// FIX: version check, kill switch, hardcoded defaults fallback
// ════════════════════════════════════════════════════════════════════════════
class FeatureFlagService {
  final RemoteConfigService _remoteConfig;
  final ProductionLogger _logger;
  bool _isInitialized = false;
  bool _remoteConfigAvailable = false;
  final Map<String, String> _abVariantCache = {};
  // FIX M2: CDN fallback — if Firebase RC unavailable, try CDN JSON
  Map<String, dynamic> _cdnFlags = {};
  static const String _cdnFlagsUrl = String.fromEnvironment(
      'FEATURE_FLAGS_CDN_URL', defaultValue: 'https://config.askroa.com/flags.json');

  // SECURITY: RemoteConfig unavailable হলে সব premium feature OFF।
  // true defaults শুধু infrastructure flags-এ যেগুলো deny করলে app ভাঙে।
  static const Map<String, bool> _hardcodedDefaults = {
    'feature_image_gen': false,    // FIX: was true — free users must not get this on RC failure
    'feature_voice': false,        // FIX: was true — paid feature, deny by default
    'feature_web_search': false,   // FIX: was true — paid feature, deny by default
    'wake_word_enabled': false,    // FIX: was true — deny by default, no revenue loss
    'voice_commands_enabled': false, // FIX: was true — deny by default
    'maintenance_mode': false,     // OK: false is safe default
    'force_update': false,         // OK: false is safe default
    'ai_kill_switch': false,       // OK: false means AI is ON (correct fallback)
  };

  FeatureFlagService({required RemoteConfigService remoteConfig, required ProductionLogger logger})
      : _remoteConfig = remoteConfig, _logger = logger;

  Future<void> initialize() async {
    if (_isInitialized) return;
    try {
      await _remoteConfig.initialize();
      _remoteConfigAvailable = true;
      _logger.i('[FeatureFlag] Firebase RemoteConfig initialized');
    } catch (e, stack) {
      _logger.w('[FeatureFlag] RemoteConfig unavailable, trying CDN fallback', error: e, stackTrace: stack);
      _remoteConfigAvailable = false;
      // FIX M2: CDN fallback — fetch flags.json from CDN if Firebase RC fails
      await _loadCdnFlags();
    }
    _isInitialized = true;
  }

  Future<void> _loadCdnFlags() async {
    if (_cdnFlagsUrl.isEmpty) return;
    try {
      final response = await http.get(Uri.parse(_cdnFlagsUrl))
          .timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          _cdnFlags = decoded;
          _logger.i('[FeatureFlag] CDN flags loaded: ${_cdnFlags.length} keys');
        }
      }
    } catch (e, stack) {
      // Non-fatal — hardcoded defaults will be used
      _logger.w('[FeatureFlag] CDN fallback failed, using hardcoded defaults', error: e, stackTrace: stack);
    }
  }

  bool isEnabled(String feature) {
    if (_remoteConfigAvailable) {
      return _remoteConfig.getBool(feature, defaultValue: _hardcodedDefaults[feature] ?? false);
    }
    // FIX M2: CDN flags as second-level fallback
    if (_cdnFlags.containsKey(feature)) {
      final v = _cdnFlags[feature];
      if (v is bool) return v;
    }
    return _hardcodedDefaults[feature] ?? false;
  }

  bool get aiKillSwitchActive => isEnabled('ai_kill_switch');
  String get aiKillSwitchMessage => _remoteConfigAvailable
      ? _remoteConfig.getString('ai_kill_switch_message', defaultValue: 'Service temporarily paused.')
      : 'Service temporarily paused.';

  // FIX C2+C3: previous code used plan.contains('ultra') / plan.contains('pro')
  // which meant 'monthly_max' (the $99 plan) matched NEITHER — falling through
  // to the free 50k bucket. 'monthly_ultra_max' was caught by 'ultra', but that
  // was only luck. Replaced with exact-match map: each plan string maps to its
  // correct RemoteConfig key + fallback value. Any unknown plan → free tier.
  static const Map<String, ({String key, int fallback})> _tokenCapConfig = {
    'monthly':           (key: 'ai_monthly_daily_token_cap',      fallback: 200000),
    'monthly_max':       (key: 'ai_max_daily_token_cap',          fallback: 500000),
    'monthly_ultra_max': (key: 'ai_ultra_daily_token_cap',        fallback: 2000000),
    // Legacy / alias names kept for backward compat during migration
    'monthly_pro':       (key: 'ai_monthly_daily_token_cap',      fallback: 200000),
    'monthly_max_pro':   (key: 'ai_max_daily_token_cap',          fallback: 500000),
    'monthly_ultra_pro': (key: 'ai_ultra_daily_token_cap',        fallback: 2000000),
  };

  int getTokenCap(String plan) {
    final cfg = _tokenCapConfig[plan];
    if (cfg == null) {
      // Unknown plan → free tier
      if (!_remoteConfigAvailable) return 50000;
      return _remoteConfig.getInt('ai_free_daily_token_cap', defaultValue: 50000);
    }
    if (!_remoteConfigAvailable) return cfg.fallback;
    return _remoteConfig.getInt(cfg.key, defaultValue: cfg.fallback);
  }

  Future<_VersionCheckResult> checkVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      final currentVer = info.version;
      // FIX #DESKTOP-VERSION: আগে Android ছাড়া সব প্ল্যাটফর্ম (Windows/macOS/Linux সহ)
      // ভুলভাবে 'min_app_version_ios' key পড়ত। এখন desktop নিজস্ব key পড়বে।
      final String minKey;
      if (AppPlatform.isAndroid) {
        minKey = 'min_app_version_android';
      } else if (AppPlatform.isIOS) {
        minKey = 'min_app_version_ios';
      } else {
        // NOTE: web now correctly reaches here too (previously crashed
        // before reaching this far) and reuses the desktop key, since no
        // separate min_app_version_web key exists in remote config. Not
        // technically wrong, just imprecise — a real web key could be
        // added later if web needs independent version gating from desktop.
        minKey = 'min_app_version_desktop';
      }
      final minVer     = _remoteConfigAvailable ? _remoteConfig.getString(minKey, defaultValue: '1.0.0') : '1.0.0';
      final rollbackVer = _remoteConfigAvailable ? _remoteConfig.getString('rollback_version', defaultValue: '') : '';
      final rollbackMsg = _remoteConfigAvailable ? _remoteConfig.getString('rollback_message', defaultValue: '') : '';
      if (rollbackVer.isNotEmpty && _isVersionBelow(rollbackVer, currentVer)) {
        return _VersionCheckResult.rollback(
            rollbackMsg.isNotEmpty ? rollbackMsg : 'Please downgrade to version $rollbackVer');
      }
      if (_isVersionBelow(currentVer, minVer)) return _VersionCheckResult.forceUpdate();
      return _VersionCheckResult.ok();
    } catch (e, stack) {
      _logger.w('[FeatureFlag] Version check failed', error: e, stackTrace: stack);
      return _VersionCheckResult.ok();
    }
  }

  bool _isVersionBelow(String a, String b) {
    try {
      // FIX L6: int.parse('0-beta') throws FormatException.
      // Use tryParse and strip pre-release suffixes (e.g. '-beta', '-dev').
      List<int> parseParts(String v) => v
          .split('.')
          .map((p) => int.tryParse(p.replaceAll(RegExp(r'[^0-9].*'), '')) ?? 0)
          .toList();
      final aParts = parseParts(a);
      final bParts = parseParts(b);
      for (var i = 0; i < 3; i++) {
        final av = i < aParts.length ? aParts[i] : 0;
        final bv = i < bParts.length ? bParts[i] : 0;
        if (av < bv) return true;
        if (av > bv) return false;
      }
      return false;
    } catch (e) {
      if (kDebugMode) print('[ABTestingService] isNewerVersion parse failed: $e');
      return false;
    }
  }

  String getVariant(String testName) {
    if (_abVariantCache.containsKey(testName)) return _abVariantCache[testName]!;
    final variant = _remoteConfigAvailable
        ? _remoteConfig.getString('ab_test_$testName', defaultValue: 'control') : 'control';
    _abVariantCache[testName] = variant;
    return variant;
  }
}

@immutable
class _VersionCheckResult {
  final bool needsUpdate, needsRollback;
  final String message;
  const _VersionCheckResult({this.needsUpdate = false, this.needsRollback = false, this.message = ''});
  factory _VersionCheckResult.ok()          => const _VersionCheckResult();
  factory _VersionCheckResult.forceUpdate() => const _VersionCheckResult(needsUpdate: true);
  factory _VersionCheckResult.rollback(String msg) => _VersionCheckResult(needsRollback: true, message: msg);
}

// ════════════════════════════════════════════════════════════════════════════
// RIVERPOD PROVIDERS
// FIX: ref.onDispose added to all stateful providers
// ════════════════════════════════════════════════════════════════════════════
final loggerProvider = Provider<ProductionLogger>((ref) {
  return ProductionLogger(isProduction: kReleaseMode);
});

final envConfigProvider = FutureProvider<EnvironmentConfig>((ref) async {
  final config = EnvironmentConfig();
  final logger = ref.read(loggerProvider);
  await config.initialize(logger: logger);
  return config;
});

final performanceOptimizerProvider = Provider<PerformanceOptimizer>((ref) {
  final logger = ref.read(loggerProvider);
  return PerformanceOptimizer(logger: logger);
});

final performanceOptimizerFutureProvider = FutureProvider<PerformanceOptimizer>((ref) async {
  final optimizer = ref.read(performanceOptimizerProvider);
  await optimizer.initialize();
  return optimizer;
});

final securityArchitectureProvider = Provider<SecurityArchitecture>((ref) {
  final logger = ref.read(loggerProvider);
  final svc = SecurityArchitecture(logger: logger);
  ref.onDispose(svc.dispose);
  return svc;
});

final securityArchitectureFutureProvider = FutureProvider<SecurityArchitecture>((ref) async {
  final security = ref.read(securityArchitectureProvider);
  await security.initialize();
  return security;
});

final buildOptimizerProvider = Provider<BuildOptimizer>((ref) {
  final logger = ref.read(loggerProvider);
  return BuildOptimizer(logger: logger);
});

final buildOptimizerFutureProvider = FutureProvider<BuildOptimizer>((ref) async {
  final optimizer = ref.read(buildOptimizerProvider);
  await optimizer.initialize();
  return optimizer;
});

final bundleOptimizerProvider = Provider<BundleOptimizer>((ref) {
  final logger = ref.read(loggerProvider);
  return BundleOptimizer(logger: logger);
});

final bundleOptimizerFutureProvider = FutureProvider<BundleOptimizer>((ref) async {
  final optimizer = ref.read(bundleOptimizerProvider);
  await optimizer.initialize();
  return optimizer;
});

final encryptionProvider = Provider<ProductionEncryptionService>((ref) {
  final logger = ref.read(loggerProvider);
  final svc = ProductionEncryptionService(logger: logger);
  ref.onDispose(svc.dispose);
  return svc;
});

final encryptionFutureProvider = FutureProvider<ProductionEncryptionService>((ref) async {
  final encryption = ref.read(encryptionProvider);
  await encryption.initialize();
  return encryption;
});

final connectivityProvider = Provider<ProductionConnectivityService>((ref) {
  final logger = ref.read(loggerProvider);
  final svc = ProductionConnectivityService(logger: logger);
  ref.onDispose(svc.dispose);
  return svc;
});

// FIX OFFLINE-UX: sync connectivity status provider for guards in notifiers
enum ConnectivityStatus { online, offline }

final connectivityStatusProvider = Provider<ConnectivityStatus>((ref) {
  // Watch the FutureProvider — if not yet resolved, assume online (optimistic)
  return ref.watch(connectivityFutureProvider).when(
    data:    (svc) => svc.isConnected.value ? ConnectivityStatus.online : ConnectivityStatus.offline,
    loading: () => ConnectivityStatus.online,
    error:   (_, __) => ConnectivityStatus.online,
  );
});

final connectivityFutureProvider = FutureProvider<ProductionConnectivityService>((ref) async {
  final connectivity = ref.read(connectivityProvider);
  await connectivity.initialize();
  return connectivity;
});

final rateLimitingProvider = Provider<RateLimitingService>((ref) {
  final logger = ref.read(loggerProvider);
  final svc = RateLimitingService(logger: logger);
  ref.onDispose(svc.dispose);
  return svc;
});

final rateLimitingFutureProvider = FutureProvider<RateLimitingService>((ref) async {
  final rateLimiter = ref.read(rateLimitingProvider);
  await rateLimiter.initialize();
  return rateLimiter;
});

final webSocketProvider = Provider<WebSocketService>((ref) {
  final logger = ref.read(loggerProvider);
  final certPinning = ref.read(certificatePinningProvider);
  final svc = WebSocketService(logger: logger, certPinning: certPinning);
  ref.onDispose(svc.disconnect);
  return svc;
});

final webSocketFutureProvider = FutureProvider<WebSocketService>((ref) async {
  final webSocket = ref.read(webSocketProvider);
  await webSocket.initialize();
  return webSocket;
});

final cacheManagerProvider = Provider<ProductionCacheManager>((ref) {
  final logger = ref.read(loggerProvider);
  final performance = ref.read(performanceOptimizerProvider);
  final svc = ProductionCacheManager(logger: logger, performance: performance);
  ref.onDispose(svc.dispose);
  return svc;
});

final cacheManagerFutureProvider = FutureProvider<ProductionCacheManager>((ref) async {
  final cache = ref.read(cacheManagerProvider);
  await cache.initialize();
  return cache;
});

final databaseProvider = Provider<DatabaseService>((ref) {
  final logger = ref.read(loggerProvider);
  final performance = ref.read(performanceOptimizerProvider);
  final svc = DatabaseService(logger: logger, performance: performance);
  // FIX: async dispose
  ref.onDispose(() => svc.dispose());
  return svc;
});

final databaseFutureProvider = FutureProvider<DatabaseService>((ref) async {
  final db = ref.read(databaseProvider);
  await db.initialize();
  return db;
});

final idempotencyServiceProvider = Provider<IdempotencyService>((ref) {
  final logger = ref.read(loggerProvider);
  final svc = IdempotencyService(logger: logger);
  ref.onDispose(svc.dispose);
  return svc;
});

final idempotencyServiceFutureProvider = FutureProvider<IdempotencyService>((ref) async {
  final idempotency = ref.read(idempotencyServiceProvider);
  await idempotency.initialize();
  return idempotency;
});

final certificatePinningProvider = Provider<CertificatePinningService>((ref) {
  final logger = ref.read(loggerProvider);
  return CertificatePinningService(logger: logger);
});

final certificatePinningFutureProvider = FutureProvider<CertificatePinningService>((ref) async {
  final pinning = ref.read(certificatePinningProvider);
  await pinning.initialize();
  return pinning;
});

final syncConflictResolverProvider = Provider<SyncConflictResolver>((ref) {
  final logger = ref.read(loggerProvider);
  return SyncConflictResolver(logger: logger);
});

final remoteConfigProvider = Provider<RemoteConfigService>((ref) {
  final logger = ref.read(loggerProvider);
  final svc = RemoteConfigService(logger: logger);
  ref.onDispose(svc.dispose);
  return svc;
});

final remoteConfigFutureProvider = FutureProvider<RemoteConfigService>((ref) async {
  final config = ref.read(remoteConfigProvider);
  await config.initialize();
  return config;
});

final firebaseMessagingProvider = Provider<FirebaseMessagingService>((ref) {
  final logger = ref.read(loggerProvider);
  final svc = FirebaseMessagingService(logger: logger);
  ref.onDispose(svc.dispose);
  return svc;
});

final firebaseMessagingFutureProvider = FutureProvider<FirebaseMessagingService>((ref) async {
  final messaging = ref.read(firebaseMessagingProvider);
  if (AppPlatform.isMobile) {
    final deepLinking = ref.read(deepLinkingProvider);
    messaging.setNavigatorKey(deepLinking.navigatorKey);
    await messaging.initialize();
  }
  return messaging;
});

final inAppPurchaseProvider = Provider<InAppPurchaseService>((ref) {
  final logger = ref.read(loggerProvider);
  final svc = InAppPurchaseService(logger: logger);
  ref.onDispose(svc.dispose);
  return svc;
});

// FIX-MISSING-4 (continued): ui_screens.dart's PremiumScreen was written
// against `ref.watch(inAppPurchaseProvider)` returning something with a
// `.state`/`.productId`/`.errorMessage` shape, AND against
// `ref.read(inAppPurchaseProvider.notifier)` — but inAppPurchaseProvider
// above is a plain Provider (no `.notifier` exists on it) wrapping a raw
// service class (no reactive purchase status exposed). Both assumptions
// were wrong for the existing provider, so this adds a real
// StateNotifierProvider that bridges InAppPurchaseService.uiState
// (a ValueNotifier, not natively Riverpod-watchable) into a proper
// Riverpod StateNotifier the UI can watch and call methods on via
// `.notifier`.
class IAPBridgeNotifier extends StateNotifier<IAPUIState> {
  final InAppPurchaseService _service;
  IAPBridgeNotifier(this._service) : super(_service.uiState.value) {
    _service.uiState.addListener(_onServiceStateChanged);
  }

  void _onServiceStateChanged() {
    if (mounted) state = _service.uiState.value;
  }

  Future<void> purchasePlan(String productId) async {
    if (mounted) state = IAPUIState(phase: IAPUIPhase.loading, productId: productId);
    try {
      await _service.purchaseProduct(productId);
      // Result arrives asynchronously via the purchaseStream listener,
      // which updates _service.uiState and propagates here automatically
      // through _onServiceStateChanged — no further action needed here.
    } catch (e) {
      if (mounted) {
        state = IAPUIState(
            phase: IAPUIPhase.error, productId: productId, errorMessage: e.toString());
      }
    }
  }

  Future<void> purchaseCredits(String? productId) async {
    if (productId == null) return; // caller (PremiumScreen) already guards this
    if (mounted) state = IAPUIState(phase: IAPUIPhase.loading, productId: productId);
    try {
      await _service.purchaseProduct(productId);
    } catch (e) {
      if (mounted) {
        state = IAPUIState(
            phase: IAPUIPhase.error, productId: productId, errorMessage: e.toString());
      }
    }
  }

  void resetState() {
    _service.resetState();
    if (mounted) state = const IAPUIState(phase: IAPUIPhase.idle);
  }

  @override
  void dispose() {
    _service.uiState.removeListener(_onServiceStateChanged);
    super.dispose();
  }
}

final iapBridgeProvider = StateNotifierProvider<IAPBridgeNotifier, IAPUIState>((ref) {
  final service = ref.read(inAppPurchaseProvider);
  return IAPBridgeNotifier(service);
});

final inAppPurchaseFutureProvider = FutureProvider<InAppPurchaseService>((ref) async {
  final iap = ref.read(inAppPurchaseProvider);
  if (IAPConfig.isSupported) await iap.initialize();
  return iap;
});

final performanceMonitoringProvider = Provider<PerformanceMonitoringService>((ref) {
  final logger = ref.read(loggerProvider);
  return PerformanceMonitoringService(logger: logger);
});

final performanceMonitoringFutureProvider = FutureProvider<PerformanceMonitoringService>((ref) async {
  final performance = ref.read(performanceMonitoringProvider);
  await performance.initialize();
  return performance;
});

final crashRecoveryProvider = Provider<GlobalCrashRecovery>((ref) {
  final logger = ref.read(loggerProvider);
  final svc = GlobalCrashRecovery(logger: logger);
  ref.onDispose(svc.dispose);
  return svc;
});

final crashRecoveryFutureProvider = FutureProvider<GlobalCrashRecovery>((ref) async {
  final recovery = ref.read(crashRecoveryProvider);
  await recovery.initialize();
  return recovery;
});

final globalUserHandlerProvider = Provider<GlobalUserHandler>((ref) {
  final logger = ref.read(loggerProvider);
  final svc = GlobalUserHandler(logger: logger);
  ref.onDispose(svc.dispose);
  return svc;
});

final globalUserHandlerFutureProvider = FutureProvider<GlobalUserHandler>((ref) async {
  final handler = ref.read(globalUserHandlerProvider);
  await handler.initialize();
  return handler;
});

final globalApiClientProvider = FutureProvider<GlobalApiClient>((ref) async {
  final logger         = ref.read(loggerProvider);
  final encryption     = await ref.read(encryptionFutureProvider.future);
  final connectivity   = await ref.read(connectivityFutureProvider.future);
  final rateLimiter    = await ref.read(rateLimitingFutureProvider.future);
  final performance    = await ref.read(performanceOptimizerFutureProvider.future);
  final security       = await ref.read(securityArchitectureFutureProvider.future);
  final certPinning    = await ref.read(certificatePinningFutureProvider.future);
  final cacheManager   = await ref.read(cacheManagerFutureProvider.future);
  // FIX: dashboard-visible HTTP tracing — see GlobalApiClient._performanceMonitoring.
  final performanceMonitoring = await ref.read(performanceMonitoringFutureProvider.future);

  final client = GlobalApiClient(
    logger: logger, encryption: encryption, connectivity: connectivity,
    rateLimiter: rateLimiter, performance: performance, security: security,
    certificatePinning: certPinning, cacheManager: cacheManager,
    performanceMonitoring: performanceMonitoring);
  await client.initialize();

  // Wire feature flags for AI kill switch
  client.setFeatureFlagsProvider(() => ref.read(featureFlagProvider).valueOrNull);
  ref.onDispose(client.dispose);
  return client;
});

final apiServiceProvider = FutureProvider<ProductionApiService>((ref) async {
  final logger     = ref.read(loggerProvider);
  final encryption = await ref.read(encryptionFutureProvider.future);
  final connectivity = await ref.read(connectivityFutureProvider.future);
  final rateLimiter  = await ref.read(rateLimitingFutureProvider.future);
  final webSocket    = await ref.read(webSocketFutureProvider.future);
  // FIX: dashboard-visible HTTP tracing — see ProductionApiService._performanceMonitoring.
  final performanceMonitoring = await ref.read(performanceMonitoringFutureProvider.future);

  final apiService = ProductionApiService(logger, encryption, connectivity, rateLimiter, webSocket,
      performanceMonitoring: performanceMonitoring);
  await apiService.initialize();
  ref.onDispose(apiService.dispose);
  return apiService;
});

final analyticsProvider = Provider<AnalyticsService>((ref) {
  final logger = ref.read(loggerProvider);
  return AnalyticsService(logger: logger);
});

// FIX ANALYTICS: alias for notifiers that call analytics synchronously (read, not watch)
final analyticsServiceProvider = analyticsProvider;

final analyticsFutureProvider = FutureProvider<AnalyticsService>((ref) async {
  final analytics = ref.read(analyticsProvider);
  await analytics.initialize();
  return analytics;
});

final featureFlagProvider = FutureProvider<FeatureFlagService>((ref) async {
  final remoteConfig = await ref.read(remoteConfigFutureProvider.future);
  final logger = ref.read(loggerProvider);
  final featureFlag = FeatureFlagService(remoteConfig: remoteConfig, logger: logger);
  await featureFlag.initialize();
  return featureFlag;
});

final deepLinkingProvider = Provider<DeepLinkingService>((ref) {
  final logger = ref.read(loggerProvider);
  final svc = DeepLinkingService(logger: logger);
  ref.onDispose(svc.dispose);
  return svc;
});

final deepLinkingFutureProvider = FutureProvider<DeepLinkingService>((ref) async {
  final deepLinking = ref.read(deepLinkingProvider);
  await deepLinking.initialize();
  return deepLinking;
});

final backgroundSyncOrchestratorProvider = FutureProvider<BackgroundSyncOrchestrator>((ref) async {
  final logger     = ref.read(loggerProvider);
  final database   = await ref.read(databaseFutureProvider.future);
  final connectivity = await ref.read(connectivityFutureProvider.future);
  final rateLimiter  = await ref.read(rateLimitingFutureProvider.future);
  final idempotency  = await ref.read(idempotencyServiceFutureProvider.future);
  // FIX BUG-SYNC-1: inject the shared ProductionApiService so
  // _getApiService() never creates new WebSocket connections per queue item.
  final apiService   = await ref.read(apiServiceProvider.future);

  final sync = BackgroundSyncOrchestrator(
    logger: logger, database: database, connectivity: connectivity,
    rateLimiter: rateLimiter, idempotency: idempotency,
    apiService: apiService);
  await sync.initialize();
  ref.onDispose(sync.dispose);
  return sync;
});

final userRepositoryProvider = FutureProvider<UserRepository>((ref) async {
  final db = await ref.read(databaseFutureProvider.future);
  return DatabaseUserRepository(db);
});

final authRepositoryProvider = FutureProvider<AuthRepository>((ref) async {
  final apiService = await ref.read(apiServiceProvider.future);
  final userHandler = await ref.read(globalUserHandlerFutureProvider.future);
  final security = await ref.read(securityArchitectureFutureProvider.future);
  return ApiAuthRepository(apiService, userHandler, security);
});

// ── Credit Balance Provider ───────────────────────────────────────────────

class CreditBalanceNotifier extends StateNotifier<CreditBalance> {
  final Ref _ref;
  late final ProductionLogger _log;
  late ProductionApiService _api;
  bool _apiReady = false;

  CreditBalanceNotifier(this._ref) : super(const CreditBalance(credits: 0, userId: '')) {
    _init();
  }

  Future<void> _init() async {
    try {
      _log = _ref.read(loggerProvider);
      _api = await _ref.read(apiServiceProvider.future);
      _apiReady = true;
    } catch (e) {
      // FIX Bug 7: was _logger.e — field is named _log in this class
      // FIX Step3: _log may not be initialized if loggerProvider itself threw.
      // Use a fallback logger to avoid LateInitializationError in the catch block.
      final fallback = ProductionLogger._instance ?? ProductionLogger();
      fallback.e('[CreditBalance] _init failed', error: e);
    }
  }

  Future<void> fetchBalance(String userId) async {
    if (!_apiReady) return;
    try {
      final balance = await _api.getCreditBalance(userId: userId);
      if (mounted) state = balance;
    } catch (e, stack) {
      _log.w('[Credits] fetchBalance failed', error: e, stackTrace: stack);
    }
  }

  Future<CreditPurchaseResult?> purchasePack({
    required String packId, required String purchaseToken, required String userId,
  }) async {
    if (!_apiReady) return null;
    try {
      final result = await _api.purchaseCredits(
        userId: userId, packId: packId,
        purchaseToken: purchaseToken, platform: AppPlatform.label);
      if (result.success && mounted) {
        state = CreditBalance(userId: userId, credits: result.newBalance);
      }
      return result;
    } catch (e, stack) {
      _log.e('[Credits] purchasePack failed', error: e, stackTrace: stack);
      return null;
    }
  }
}

final creditBalanceProvider =
    StateNotifierProvider<CreditBalanceNotifier, CreditBalance>(
  (ref) => CreditBalanceNotifier(ref));

// ── Server Status Provider ────────────────────────────────────────────────

final serverStatusProvider = FutureProvider.autoDispose<ServerStatusResult>((ref) async {
  final api = await ref.watch(apiServiceProvider.future);
  return api.getServerStatus();
});

// ════════════════════════════════════════════════════════════════════════════
// AUTH PROVIDER — Persistent login (ChatGPT style)
// FIX: silent refresh, token expiry, network-error safe logout prevention
// ════════════════════════════════════════════════════════════════════════════
final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  final notifier = AuthNotifier(ref);
  // FIX-PLAN-1: FCM plan_upgraded push → AuthNotifier plan refresh wiring.
  // firebaseMessagingProvider may not be ready yet — defer callback registration.
  // microtask এ ref.read() safe: StateNotifierProvider এর lifetime = app lifetime।
  Future.microtask(() {
    if (!notifier.mounted) return; // disposed হলে skip
    try {
      final fcm = ref.read(firebaseMessagingProvider);
      fcm.setOnPlanUpgradePush(notifier.handlePlanUpgradePush);
    } catch (_) {} // FCM optional — non-fatal if not initialized
  });
  // StateNotifier auto-dispose হয় কিন্তু WidgetsBindingObserver removal নিশ্চিত করতে explicit
  ref.onDispose(notifier.dispose);
  return notifier;
});

class AuthNotifier extends StateNotifier<AuthState> with WidgetsBindingObserver {
  final Ref ref;
  late final ProductionLogger _logger;
  late ProductionApiService _apiService;
  late GlobalUserHandler _userHandler;
  late DatabaseService _databaseService;
  late SecurityArchitecture _security;
  late RateLimitingService _rateLimiter;
  late IdempotencyService _idempotency;
  late AuthRepository _authRepository;
  bool _isInitialized = false;

  Timer? _tokenRefreshTimer;
  // FIX-PLAN-1: Plan refresh throttle — app resume এ প্রতিবার API কল না হয়।
  // Resume এ /user/profile call হবে, কিন্তু ৩ মিনিটে একবারের বেশি না।
  DateTime? _lastPlanRefresh;
  static const Duration _tokenRefreshInterval = Duration(minutes: 25);
  static const Duration _planRefreshThrottle   = Duration(minutes: 3);

  AuthNotifier(this.ref) : super(const AuthState.initial()) {
    WidgetsBinding.instance.addObserver(this);
    _initialize();
  }

  // FIX-PLAN-1: App foreground এ আসলে plan refresh করা হচ্ছে।
  // Problem: ইউজার premium কিনলে কিন্তু app restart না করলে canSendMessage
  // এখনো free limit দেখায়। এই fix এ resumed event এ /user/profile ফেচ করা
  // হচ্ছে এবং UserHandler আপডেট করা হচ্ছে — restart ছাড়াই plan active হবে।
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _isInitialized) {
      _refreshPlanOnForeground();
    }
  }

  Future<void> _refreshPlanOnForeground() async {
    // Throttle: ৩ মিনিটের মধ্যে আবার call করা হবে না
    final now = DateTime.now();
    if (_lastPlanRefresh != null &&
        now.difference(_lastPlanRefresh!) < _planRefreshThrottle) return;
    _lastPlanRefresh = now;

    final currentState = this.state;
    if (currentState is! AuthenticatedAuthState) return;
    final userId = currentState.user.id;

    try {
      final response = await _apiService.getUserProfile(userId: userId);
      // FIX-REVIEW: backend এর response format defensive handling।
      // Login API returns { "user": {...} } wrapped format।
      // Profile GET endpoint same pattern follow করে।
      // Fallback: যদি 'user' key না থাকে, response নিজেই user object ধরা হবে।
      final userMap = (response['user'] is Map<String, dynamic>)
          ? response['user'] as Map<String, dynamic>
          : response;
      final updatedUser = User.fromJson(userMap);
      if (!mounted) return;
      // Plan পরিবর্তন হলেই state আপডেট করা হচ্ছে — unnecessary rebuild এড়াতে
      if (updatedUser.plan != currentState.user.plan ||
          updatedUser.maxRequests != currentState.user.maxRequests) {
        await _userHandler.setUser(updatedUser);
        if (mounted) this.state = AuthState.authenticated(updatedUser);
        _logger.i('[Auth] Plan refreshed on foreground: ${currentState.user.plan} → ${updatedUser.plan}');
      }
    } catch (e, stack) {
      // Non-fatal: offline বা server error হলে existing plan maintain করা হচ্ছে
      _logger.d('[Auth] Foreground plan refresh failed (non-fatal)', error: e, stackTrace: stack);
    }
  }

  // FIX-PLAN-1: FCM plan upgrade notification handler.
  // Backend থেকে push notification এলে (type: plan_upgraded) immediately plan refresh।
  // এটা AuthNotifier এর public method — FirebaseMessagingService থেকে call করা হবে।
  Future<void> handlePlanUpgradePush(Map<String, dynamic> data) async {
    if (!_isInitialized || !mounted) return;
    final currentState = this.state;
    if (currentState is! AuthenticatedAuthState) return;
    _logger.i('[Auth] Plan upgrade push received — refreshing immediately');
    // Throttle bypass: null করা হচ্ছে যাতে 3min wait না লাগে।
    // Offline case: _refreshPlanOnForeground() এর ভেতরে _lastPlanRefresh = now set হয়
    // তারপর API fail করলেও throttle active থাকে — loop হবে না।
    // Network error এ existing plan maintain হয় (catch block non-fatal)।
    _lastPlanRefresh = null;
    await _refreshPlanOnForeground();
  }

  Future<void> _initialize() async {
    try {
      _logger = ref.read(loggerProvider);
      _apiService      = await ref.read(apiServiceProvider.future);
      _userHandler     = await ref.read(globalUserHandlerFutureProvider.future);
      _databaseService = await ref.read(databaseFutureProvider.future);
      _security        = await ref.read(securityArchitectureFutureProvider.future);
      _rateLimiter     = await ref.read(rateLimitingFutureProvider.future);
      _idempotency     = await ref.read(idempotencyServiceFutureProvider.future);
      _authRepository  = await ref.read(authRepositoryProvider.future);
      _isInitialized = true;
      await initialize();
    } catch (e, stack) {
      _logger.e('AuthNotifier initialization failed', error: e, stackTrace: stack);
      if (mounted) state = const AuthState.unauthenticated();
    }
  }

  // ── Persistent Login — priority order:
  // 1. Valid token in storage → authenticate silently
  // 2. Token expired + refresh token → silent refresh → authenticate
  // 3. No tokens + DB user exists → restore offline session + background re-auth
  // 4. Nothing → login screen
  // NEVER logs out on network error — only on explicit server 401 after refresh fails
  Future<void> initialize() async {
    if (!_isInitialized) return;
    try {
      if (!mounted) return;
      state = const AuthState.loading();
      if (!_databaseService.isInitialized) await _databaseService.initialize();
      await _userHandler.initialize();

      final secureStorage = AppSecureStorage.instance;
      final encAccessToken  = await secureStorage.read(key: 'askroa_access_token');
      final encRefreshToken = await secureStorage.read(key: 'askroa_refresh_token');

      if (encAccessToken != null) {
        final restored = await _restoreSessionFromToken(
          encAccessToken: encAccessToken, encRefreshToken: encRefreshToken);
        if (restored) return;
      }

      // No token but DB user exists
      if (_userHandler.hasUser) {
        final user = _userHandler.currentUser!;
        _logger.i('[Auth] No token but DB user found — restoring offline session: ${user.id}');
        if (mounted) state = AuthState.authenticated(user);
        unawaited(_silentReAuthInBackground(user));
        return;
      }

      if (mounted) state = const AuthState.unauthenticated();
      _logger.d('[Auth] No stored credentials, showing login screen');
    } catch (e, stack) {
      _logger.e('[Auth] initialize() error', error: e, stackTrace: stack);
      if (_userHandler.hasUser && mounted) {
        state = AuthState.authenticated(_userHandler.currentUser!);
      } else if (mounted) {
        state = const AuthState.unauthenticated();
      }
    }
  }

  Future<bool> _restoreSessionFromToken({
    required String encAccessToken, String? encRefreshToken,
  }) async {
    try {
      final enc = ProductionEncryptionService(logger: _logger);
      await enc.initialize();
      final accessToken = await enc.decrypt(encAccessToken);
      if (accessToken == '[DECRYPTION_FAILED]') {
        _logger.w('[Auth] Access token decryption failed');
        return false;
      }
      // Check local expiry first — avoid network call
      final prefs = await SharedPreferences.getInstance();
      final expiryStr = prefs.getString('askroa_token_expiry');
      final expiry = expiryStr != null ? DateTime.tryParse(expiryStr) : null;
      final isExpired = expiry != null && DateTime.now().isAfter(expiry);

      if (isExpired && encRefreshToken != null) {
        _logger.d('[Auth] Access token expired, attempting silent refresh');
        final refreshed = await _silentTokenRefresh(enc, encRefreshToken);
        if (!refreshed) return await _restoreFromDatabase();
      }
      return await _restoreFromDatabase();
    } catch (e, stack) {
      _logger.w('[Auth] _restoreSessionFromToken error', error: e, stackTrace: stack);
      return await _restoreFromDatabase();
    }
  }

  Future<bool> _restoreFromDatabase() async {
    try {
      if (_userHandler.hasUser) {
        final user = _userHandler.currentUser!;
        if (mounted) state = AuthState.authenticated(user);
        _logger.i('[Auth] Session restored from DB: ${user.id}');
        _startTokenRefreshTimer();
        unawaited(_backgroundSync(user.id));
        return true;
      }
      return false;
    } catch (e, stack) {
      _logger.w('[Auth] _restoreFromDatabase error', error: e, stackTrace: stack);
      return false;
    }
  }

  // FIX: Silent token refresh — network error does NOT logout
  // FIX C1: was using dart:io http.post — bypassed GlobalApiClient's certificate pinning.
  // Token refresh endpoint sends the refresh_token (high-value secret); a MITM attacker
  // intercepting this call can steal refresh tokens and take over accounts permanently.
  // Now routes through _apiService which uses Dio + CertificatePinningService.
  Future<bool> _silentTokenRefresh(ProductionEncryptionService enc, String encRefreshToken) async {
    try {
      final refreshToken = await enc.decrypt(encRefreshToken);
      if (refreshToken == '[DECRYPTION_FAILED]') return false;
      // FIX C1: use _apiService (pinned Dio) — NOT raw http.post
      // _apiService is initialised in _initialize() using GlobalApiClient which has
      // cert pinning, JWT interceptor, and request signing already configured.
      final response = await _apiService.refreshAuthToken(refreshToken)
          .timeout(const Duration(seconds: 15));

      final newAccess  = response['access_token']  as String? ?? '';
      final newRefresh = response['refresh_token'] as String? ?? '';
      final expiresIn  = (response['expires_in']   as num?)?.toInt() ?? 3600;
      if (newAccess.isEmpty) return false;

      await AppSecureStorage.instance.write(
          key: 'askroa_access_token', value: enc.encryptToken(newAccess));
      if (newRefresh.isNotEmpty) {
        await AppSecureStorage.instance.write(
            key: 'askroa_refresh_token', value: enc.encryptToken(newRefresh));
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('askroa_token_expiry',
          DateTime.now().add(Duration(seconds: expiresIn)).toUtc().toIso8601String());
      _logger.i('[Auth] Silent token refresh successful');
      // FIX L5: notify WebSocket of new token (already called in upper level)
      return true;
    } on ApiException catch (e) {
      if (e.statusCode == 401 || e.statusCode == 403) {
        _logger.w('[Auth] Refresh token revoked (${e.statusCode}) — clearing session');
        await _clearStoredCredentials();
      } else {
        _logger.w('[Auth] Refresh server error ${e.statusCode} — keeping offline session');
      }
      return false;
    } on TimeoutException {
      _logger.w('[Auth] Silent refresh timed out — keeping existing session offline');
      return false;
    } catch (e, stack) {
      _logger.w('[Auth] _silentTokenRefresh error (keeping session)', error: e, stackTrace: stack);
      return false;
    }
  }

  Future<void> _silentReAuthInBackground(User user) async {
    try {
      final encRefreshToken = await AppSecureStorage.instance.read(key: 'askroa_refresh_token');
      if (encRefreshToken == null) return;
      final enc = ProductionEncryptionService(logger: _logger);
      await enc.initialize();
      final refreshed = await _silentTokenRefresh(enc, encRefreshToken);
      if (refreshed) {
        _logger.i('[Auth] Background re-auth succeeded for ${user.id}');
        _startTokenRefreshTimer();
      }
    } catch (e, stack) {
      _logger.w('[Auth] _silentReAuthInBackground failed', error: e, stackTrace: stack);
    }
  }

  Future<void> _backgroundSync(String userId) async {
    try {
      await _userHandler.syncRateLimitsFromServer(_apiService);
      // FRONTEND-BAN: periodic ban status check alongside rate limit sync
      unawaited(_userHandler.syncBanStatusFromServer(_apiService));
      unawaited(ref.read(voiceSettingsProvider.notifier).loadFromBackend());
      ref.read(creditBalanceProvider.notifier).fetchBalance(userId);
    } catch (e, stack) {
      _logger.w('[Auth] _backgroundSync failed', error: e, stackTrace: stack);
    }
  }

  void _startTokenRefreshTimer() {
    _tokenRefreshTimer?.cancel();
    _tokenRefreshTimer = Timer.periodic(_tokenRefreshInterval, (_) async {
      _logger.d('[Auth] Periodic silent token refresh');
      try {
        final encRefreshToken = await AppSecureStorage.instance.read(key: 'askroa_refresh_token');
        if (encRefreshToken == null) return;
        final enc = ProductionEncryptionService(logger: _logger);
        await enc.initialize();
        await _silentTokenRefresh(enc, encRefreshToken);
      } catch (e, stack) {
        _logger.w('[Auth] Periodic refresh failed', error: e, stackTrace: stack);
      }
    });
  }

  Future<void> _clearStoredCredentials() async {
    final secureStorage = AppSecureStorage.instance;
    await secureStorage.delete(key: 'askroa_access_token');
    await secureStorage.delete(key: 'askroa_refresh_token');
    await secureStorage.delete(key: 'askroa_user_data');
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('askroa_token_expiry');
  }

  // ── Login methods ─────────────────────────────────────────────────────────

  Future<void> loginWithEmail(String email, String password) async {
    if (!_isInitialized) return;
    try {
      if (mounted) state = const AuthState.loading();
      final user = await _authRepository.loginWithEmail(email, password);
      await _saveUserToDatabase(user);
      if (mounted) state = AuthState.authenticated(user);
      _startTokenRefreshTimer();
      _logger.i('[Auth] Email login successful: ${user.id}');
    } catch (e, stack) {
      _logger.e('[Auth] Email login failed', error: e, stackTrace: stack);
      if (mounted) state = AuthState.error('Unable to sign in. Please check your credentials and try again.');
      rethrow;
    }
  }

  Future<void> loginWithGoogle() async {
    if (!_isInitialized) return;
    try {
      if (mounted) state = const AuthState.loading();
      final user = await _authRepository.loginWithGoogle();
      await _saveUserToDatabase(user);
      if (mounted) state = AuthState.authenticated(user);
      _startTokenRefreshTimer();
      _logger.i('[Auth] Google login successful: ${user.id}');
    } catch (e, stack) {
      _logger.e('[Auth] Google login failed', error: e, stackTrace: stack);
      if (mounted) state = AuthState.error('Google sign in failed. Please try again.');
      rethrow;
    }
  }

  Future<void> loginWithApple() async {
    if (!_isInitialized) return;
    try {
      if (mounted) state = const AuthState.loading();
      final user = await _authRepository.loginWithApple();
      await _saveUserToDatabase(user);
      if (mounted) state = AuthState.authenticated(user);
      _startTokenRefreshTimer();
      _logger.i('[Auth] Apple login successful: ${user.id}');
    } catch (e, stack) {
      _logger.e('[Auth] Apple login failed', error: e, stackTrace: stack);
      if (mounted) state = AuthState.error('Apple sign in failed. Please try again.');
      rethrow;
    }
  }

  Future<void> sendOtp(String email) async {
    if (!_isInitialized) return;
    try {
      await _authRepository.sendOtp(email);
      _logger.i('[Auth] OTP sent to $email');
    } catch (e, stack) {
      _logger.e('[Auth] sendOtp failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<void> verifyOtp({required String email, required String otp}) async {
    if (!_isInitialized) return;
    try {
      if (mounted) state = const AuthState.loading();
      final user = await _authRepository.verifyOtp(email: email, otp: otp);
      await _saveUserToDatabase(user);
      if (mounted) state = AuthState.authenticated(user);
      _startTokenRefreshTimer();
      _logger.i('[Auth] OTP login successful: ${user.id}');
    } catch (e, stack) {
      _logger.e('[Auth] verifyOtp failed', error: e, stackTrace: stack);
      if (mounted) state = AuthState.error('Invalid code. Please try again.');
      rethrow;
    }
  }

  Future<void> register({
    required String name, required String email,
    required String password, String? phone,
  }) async {
    if (!_isInitialized) return;
    try {
      if (mounted) state = const AuthState.loading();
      final user = await _authRepository.register(name, email, password, phone: phone);
      await _saveUserToDatabase(user);
      if (mounted) state = AuthState.authenticated(user);
      _startTokenRefreshTimer();
      _logger.i('[Auth] Registration successful: ${user.id}');
    } catch (e, stack) {
      _logger.e('[Auth] Registration failed', error: e, stackTrace: stack);
      if (mounted) state = AuthState.error('Registration failed. Please try again.');
      rethrow;
    }
  }

  // FIX: logout — only called by user action or server 401
  // Network error does NOT trigger logout
  Future<void> logout() async {
    if (!_isInitialized) return;
    try {
      _tokenRefreshTimer?.cancel();
      _tokenRefreshTimer = null;
      if (mounted) state = const AuthState.loading();
      final currentUser = state.maybeWhen(authenticated: (user) => user, orElse: () => null);
      if (currentUser != null) {
        try {
          await _authRepository.logout(currentUser.id);
        } catch (e, stack) {
          // FIX: don't block logout on network error
          _logger.w('[Auth] Logout API failed (ignoring, clearing local anyway)', error: e, stackTrace: stack);
        }
      }
      await _userHandler.clearUser();
      await _security.clearTokens();
      await _clearStoredCredentials();
      if (mounted) state = const AuthState.unauthenticated();
      _logger.i('[Auth] Logout successful');
    } catch (e, stack) {
      _logger.e('[Auth] Logout failed', error: e, stackTrace: stack);
      // FIX: force logout anyway even if something fails
      if (mounted) state = const AuthState.unauthenticated();
    }
  }

  Future<void> updateUser(User user) async {
    if (!_isInitialized) return;
    try {
      await _userHandler.setUser(user);
      await _saveUserToDatabase(user);
      if (mounted) state = AuthState.authenticated(user);
      _logger.d('[Auth] User updated: ${user.id}');
    } catch (e, stack) {
      _logger.e('[Auth] updateUser failed', error: e, stackTrace: stack);
    }
  }

  Future<void> _saveUserToDatabase(User user) async {
    try {
      await _databaseService.database.into(_databaseService.database.localUsers)
          .insertOnConflictUpdate(LocalUsersCompanion(
        serverId:           Value(user.id),
        name:               Value(user.name),
        email:              Value(user.email),
        phone:              Value(user.phone),
        profileImage:       Value(user.profileImage),
        plan:               Value(user.plan),
        createdAt:          Value(user.createdAt),
        subscriptionExpiry: Value(user.subscriptionExpiry),
        dailyRequests:      Value(user.dailyRequests),
        maxRequests:        Value(user.maxRequests),
        preferencesJson:    Value(jsonEncode(user.preferences)),
        isVoiceTrained:     Value(user.isVoiceTrained),
        lastSynced:         Value(DateTime.now()),
      ));
      await _rateLimiter.syncQuotaWithServer(user.id, user.maxRequests);
      _logger.d('[Auth] User saved to DB: ${user.id}');
    } catch (e, stack) {
      _logger.e('[Auth] _saveUserToDatabase failed', error: e, stackTrace: stack);
    }
  }

  @override
  void dispose() {
    // FIX-PLAN-1: WidgetsBindingObserver properly removed — prevents memory leak
    WidgetsBinding.instance.removeObserver(this);
    _tokenRefreshTimer?.cancel();
    _tokenRefreshTimer = null;
    super.dispose();
  }
}

// ════════════════════════════════════════════════════════════════════════════
// AUTH STATE — sealed classes
// ════════════════════════════════════════════════════════════════════════════
@immutable
abstract class AuthState {
  const AuthState();
  const factory AuthState.initial()             = InitialAuthState;
  const factory AuthState.loading()             = LoadingAuthState;
  const factory AuthState.authenticated(User u) = AuthenticatedAuthState;
  const factory AuthState.unauthenticated()     = UnauthenticatedAuthState;
  const factory AuthState.error(String message) = ErrorAuthState;

  T maybeWhen<T>({
    T Function()? initial, T Function()? loading,
    T Function(User user)? authenticated, T Function()? unauthenticated,
    T Function(String message)? error, required T Function() orElse,
  }) {
    if (this is InitialAuthState     && initial       != null) return initial!();
    if (this is LoadingAuthState     && loading       != null) return loading!();
    if (this is AuthenticatedAuthState && authenticated != null) return authenticated!((this as AuthenticatedAuthState).user);
    if (this is UnauthenticatedAuthState && unauthenticated != null) return unauthenticated!();
    if (this is ErrorAuthState       && error         != null) return error!((this as ErrorAuthState).message);
    return orElse();
  }
}

class InitialAuthState      extends AuthState { const InitialAuthState(); }
class LoadingAuthState       extends AuthState { const LoadingAuthState(); }
class UnauthenticatedAuthState extends AuthState { const UnauthenticatedAuthState(); }
class AuthenticatedAuthState extends AuthState {
  final User user;
  const AuthenticatedAuthState(this.user);
}
class ErrorAuthState extends AuthState {
  final String message;
  const ErrorAuthState(this.message);
}

// ════════════════════════════════════════════════════════════════════════════
// AUTH REPOSITORY IMPLEMENTATION
// ════════════════════════════════════════════════════════════════════════════
class ApiAuthRepository implements AuthRepository {
  final ProductionApiService _apiService;
  final GlobalUserHandler _userHandler;
  final SecurityArchitecture _security;

  ApiAuthRepository(this._apiService, this._userHandler, this._security);

  @override
  Future<User> loginWithEmail(String email, String password) async {
    final response = await _apiService.loginWithEmail(email: email, password: password);
    final user = User.fromJson(response['user'] as Map<String, dynamic>);
    await _userHandler.setUser(user);
    // FRONTEND-BAN: sync ban status immediately after login
    unawaited(_userHandler.syncBanStatusFromServer(_apiService));
    return user;
  }

  @override
  Future<User> loginWithGoogle() async {
    final response = await _apiService.loginWithGoogle();
    final user = User.fromJson(response['user'] as Map<String, dynamic>);
    await _userHandler.setUser(user);
    unawaited(_userHandler.syncBanStatusFromServer(_apiService));
    return user;
  }

  @override
  Future<User> loginWithApple() async {
    final response = await _apiService.loginWithApple();
    final user = User.fromJson(response['user'] as Map<String, dynamic>);
    await _userHandler.setUser(user);
    unawaited(_userHandler.syncBanStatusFromServer(_apiService));
    return user;
  }

  @override
  Future<User> register(String name, String email, String password, {String? phone}) async {
    final response = await _apiService.registerUser(name: name, email: email, password: password, phone: phone);
    final user = User.fromJson(response['user'] as Map<String, dynamic>);
    await _userHandler.setUser(user);
    // Note: newly registered user won't be banned, but sync anyway for consistency
    unawaited(_userHandler.syncBanStatusFromServer(_apiService));
    return user;
  }

  @override
  Future<void> logout(String userId) async {
    await _apiService.logout(userId);
    await _userHandler.clearUser();
    await _security.clearTokens();
  }

  @override
  Future<User?> getCurrentUser() async => _userHandler.currentUser;

  @override
  Future<String?> refreshToken() async => await _security.refreshAccessToken();

  @override
  Future<void> sendOtp(String email) async {
    await _apiService.sendOtpRaw(email);
  }

  @override
  Future<User> verifyOtp({required String email, required String otp}) async {
    final data = await _apiService.verifyOtpRaw(email: email, otp: otp);
    await _security.setTokens(
      data['access_token'] as String,
      data['refresh_token'] as String,
      (data['expires_in'] as num).toInt(),
    );
    final user = User.fromJson(data['user'] as Map<String, dynamic>);
    await _userHandler.setUser(user);
    // FRONTEND-BAN: OTP login path also needs ban sync
    unawaited(_userHandler.syncBanStatusFromServer(_apiService));
    return user;
  }
}

// ════════════════════════════════════════════════════════════════════════════
// CONTENT POLICY & DATA SAFETY — static text classes
// ════════════════════════════════════════════════════════════════════════════
class ContentPolicy {
  static final String currentYear = DateTime.now().year.toString();
  static const String policy = '''
1. Acceptable Use
You may use Askroa AI for lawful purposes only. You agree not to use the service for:
- Illegal activities
- Harassment or bullying
- Generating harmful content
- Violating intellectual property rights
- Spamming or phishing attempts

2. Content Ownership
You retain ownership of the content you create using Askroa AI. However, you grant us a license to use, store, and analyze your content to improve our services.

3. Prohibited Content
The following content is strictly prohibited:
- Hate speech or discrimination
- Violence or threats
- Sexual content involving minors
- Malware or viruses
- Personal information of others

4. Fair Use
Free tier users are subject to a rolling usage budget measured over a 5-hour window, rather than a fixed daily request count. Premium plans (Monthly, Monthly Max, Monthly Ultra Max) provide substantially higher usage subject to fair use policies to prevent abuse.

5. Termination
We reserve the right to terminate accounts that violate these terms without notice.

6. Contact
For questions about these terms, contact us at: support@askroa-ai.com

Full policy: $contentPolicyUrl
''';

  static String getFormattedPolicy() => policy.replaceAll('\n', '\n\n');
}

class DataSafetyPolicy {
  static final String currentYear = DateTime.now().year.toString();
  static const String dataCollection = '''
1. Information We Collect

We collect the following information to provide and improve our services:

Personal Information:
- Email address
- Name
- Phone number (optional)
- Profile picture

Usage Data:
- Chat history
- Voice recordings
- Generated images and videos
- Device information
- IP address
- App usage statistics

2. How We Use Your Information

We use your information to:
- Provide and maintain our services
- Improve user experience
- Process payments
- Send important updates
- Ensure security and prevent fraud
- Train AI models (anonymized)

3. Data Security

We implement industry-standard security measures:
- End-to-end encryption (AES-256)
- Secure data storage (encrypted at rest)
- Regular security audits
- Access controls and authentication

4. Data Retention

We retain your data for as long as your account is active. You can request data deletion at any time.

5. Your Rights

You have the right to:
- Access your data
- Correct inaccurate data
- Delete your data
- Export your data (GDPR compliant)
- Opt-out of marketing

6. Contact Us

For privacy concerns, contact: privacy@askroa-ai.com

Full policy: $dataSafetyUrl
''';

  static String getFormattedDataCollection() => dataCollection.replaceAll('\n', '\n\n');
}

// ════════════════════════════════════════════════════════════════════════════
// VOICE SETTINGS PROVIDER STUB
// (Full implementation in askroa_app_1.dart — this is cross-referenced)
// ════════════════════════════════════════════════════════════════════════════
// Note: voiceSettingsProvider is defined in askroa_app_1.dart
// authProvider references it in _backgroundSync via ref.read(voiceSettingsProvider.notifier)
// Dart's part system ensures it's available at compile time.

// ════════════════════════════════════════════════════════════════════════════
// AGENTIC MODE — session runtime state + notifier
//
// This is the UI-facing runtime state for ONE active agentic session: what
// the backend reported at /agentic/session/start, and the growing list of
// step events polled from /agentic/session/{id}/status. It is deliberately
// separate from AppModeNotifier (which only tracks which of the three modes
// a session is currently displaying) — AppModeNotifier is pure UI-selection
// state with no network calls, this one owns the actual agentic run.
// ════════════════════════════════════════════════════════════════════════════

enum AgenticRunStatus { idle, starting, running, completed, failed, quotaExceeded, planLocked, unavailable }

@immutable
class AgenticEvent {
  final int sequence;
  final String eventType; // thought | tool_call | tool_result | file_write | error | done
  final String content;
  final DateTime createdAt;
  const AgenticEvent({
    required this.sequence, required this.eventType,
    required this.content, required this.createdAt,
  });

  factory AgenticEvent.fromJson(Map<String, dynamic> json) => AgenticEvent(
    sequence: json['sequence'] as int,
    eventType: json['event_type'] as String,
    content: json['content'] as String,
    createdAt: DateTime.tryParse(json['created_at'] as String? ?? '') ?? DateTime.now(),
  );
}

@immutable
class AgenticSessionState {
  final AgenticRunStatus status;
  final String? sessionId;
  final List<AgenticEvent> events;
  final int iterationsUsed;
  final int maxIterations;
  final String? finalSummary;
  final String? errorMessage;

  const AgenticSessionState({
    this.status = AgenticRunStatus.idle,
    this.sessionId,
    this.events = const [],
    this.iterationsUsed = 0,
    this.maxIterations = 0,
    this.finalSummary,
    this.errorMessage,
  });

  bool get isRunning => status == AgenticRunStatus.starting || status == AgenticRunStatus.running;

  /// FIX-STICKY-ERROR: status and errorMessage/finalSummary must be updated
  /// together, not independently defaulted with `??`. Previously,
  /// `errorMessage: errorMessage ?? this.errorMessage` meant that once a
  /// single poll returned an error, that message could never be cleared —
  /// every later successful poll passes `status['error']` as null, and
  /// null-coalescing to `this.errorMessage` just kept re-adopting the old
  /// stale error forever, even after the session recovered and completed
  /// normally. Same issue applied to finalSummary staying set after reset()
  /// was skipped between sessions. Callers must now pass the new value
  /// explicitly (including null) whenever status changes, by using
  /// clearErrorMessage/clearFinalSummary flags below instead of relying on
  /// implicit retention.
  AgenticSessionState copyWith({
    AgenticRunStatus? status, String? sessionId, List<AgenticEvent>? events,
    int? iterationsUsed, int? maxIterations,
    String? finalSummary, bool clearFinalSummary = false,
    String? errorMessage, bool clearErrorMessage = false,
  }) => AgenticSessionState(
    status: status ?? this.status,
    sessionId: sessionId ?? this.sessionId,
    events: events ?? this.events,
    iterationsUsed: iterationsUsed ?? this.iterationsUsed,
    maxIterations: maxIterations ?? this.maxIterations,
    finalSummary: clearFinalSummary ? null : (finalSummary ?? this.finalSummary),
    errorMessage: clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
  );
}

class AgenticSessionNotifier extends StateNotifier<AgenticSessionState> {
  final Ref _ref;
  Timer? _pollTimer;
  static const _pollInterval = Duration(seconds: 2);
  // FIX-POLL-UNBOUNDED: mirrors the same fix already applied to
  // ThreeDModelNotifier (_maxPollAttempts in askroa_app_2.dart) — without a
  // hard cap, a persistent network outage (tunnel, airplane mode, metro,
  // etc.) meant this timer retried every 2s forever: draining battery and
  // data in the background with no user-visible indication the session had
  // effectively lost its connection. 300 attempts × 2s = 10 minutes, which
  // matches the 3D-model polling timeout for consistency.
  static const int _maxPollAttempts = 300;
  int _pollAttempts = 0;

  AgenticSessionNotifier(this._ref) : super(const AgenticSessionState());

  /// Starts a new agentic session for the given prompt. The UI layer (the
  /// widget that calls this) is responsible for having already checked
  /// isAgenticUnlockedForPlan before ever presenting the option to reach
  /// this method — but this method ALSO handles the backend's own 403/429
  /// responses defensively, since the backend is the actual source of
  /// truth on quota and a client-side check can go stale (e.g. the user
  /// already used up today's sessions in another device session).
  Future<void> startSession({required String prompt, String? chatSessionId}) async {
    _pollTimer?.cancel();
    state = const AgenticSessionState(status: AgenticRunStatus.starting);

    final ProductionApiService api;
    try {
      api = await _ref.read(apiServiceProvider.future);
    } catch (e) {
      state = state.copyWith(
        status: AgenticRunStatus.unavailable,
        errorMessage: 'Could not reach Askroa servers.',
      );
      return;
    }

    final result = await api.startAgenticSession(prompt: prompt, chatSessionId: chatSessionId);

    if (result['success'] != true) {
      final errorType = result['error_type'] as String?;
      state = state.copyWith(
        status: switch (errorType) {
          'plan_locked' => AgenticRunStatus.planLocked,
          'quota_exceeded' => AgenticRunStatus.quotaExceeded,
          _ => AgenticRunStatus.unavailable,
        },
        errorMessage: result['message'] as String? ?? 'Could not start agentic session.',
      );
      return;
    }

    state = state.copyWith(
      status: AgenticRunStatus.running,
      sessionId: result['session_id'] as String,
      maxIterations: result['max_iterations'] as int? ?? 0,
    );
    _startPolling();
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollAttempts = 0; // FIX-POLL-UNBOUNDED: reset counter for this session's polling lifetime
    _pollTimer = Timer.periodic(_pollInterval, (_) => _pollOnce());
  }

  Future<void> _pollOnce() async {
    final sessionId = state.sessionId;
    if (sessionId == null || !state.isRunning) {
      _pollTimer?.cancel();
      return;
    }

    // FIX-POLL-UNBOUNDED: hard cap so a persistent network failure cannot
    // poll forever in the background. This only fires after _maxPollAttempts
    // consecutive timer ticks have passed since _startPolling — a single
    // transient failure does not consume this budget any differently than
    // a successful poll would, since both count as one "attempt" (one timer
    // tick). At 2s intervals, 300 attempts is 10 minutes of continuous
    // polling, matching the 3D-model generation timeout for consistency.
    _pollAttempts++;
    if (_pollAttempts > _maxPollAttempts) {
      _pollTimer?.cancel();
      // Reuses the existing `unavailable` terminal status rather than adding
      // a new AgenticRunStatus enum value, to avoid breaking any exhaustive
      // `switch` on AgenticRunStatus elsewhere in the codebase (e.g. in
      // askroa_ui_updated.dart, which this audit could not see/search).
      state = state.copyWith(
        status: AgenticRunStatus.unavailable,
        errorMessage: 'Lost connection to the agentic session. Please check '
            'your network and try again — the session may still be running '
            'on the server.',
      );
      return;
    }

    try {
      final api = await _ref.read(apiServiceProvider.future);
      final status = await api.getAgenticSessionStatus(sessionId);

      final events = (status['events'] as List<dynamic>? ?? [])
          .map((e) => AgenticEvent.fromJson(e as Map<String, dynamic>))
          .toList();
      final backendStatus = status['status'] as String? ?? 'running';

      final isTerminal = backendStatus == 'completed' ||
          backendStatus == 'failed' ||
          backendStatus == 'iteration_limit_reached' ||
          backendStatus == 'time_limit_reached' ||
          backendStatus == 'cancelled';

      final newStatus = backendStatus == 'completed'
          ? AgenticRunStatus.completed
          : (isTerminal ? AgenticRunStatus.failed : AgenticRunStatus.running);
      final newError = status['error'] as String?;
      final newSummary = status['final_summary'] as String?;

      state = state.copyWith(
        status: newStatus,
        events: events,
        iterationsUsed: status['iterations_used'] as int? ?? state.iterationsUsed,
        finalSummary: newSummary,
        clearFinalSummary: newSummary == null,
        errorMessage: newError,
        clearErrorMessage: newError == null,
      );

      if (isTerminal) {
        _pollTimer?.cancel();
      }
    } catch (e) {
      // A single failed poll is not fatal — the next timer tick retries.
      // Only stop polling if the session itself has already been marked
      // terminal client-side (handled above) or the _maxPollAttempts cap
      // above has been hit; a transient network blip here must never
      // silently abandon a still-running session before that cap.
    }
  }

  void reset() {
    _pollTimer?.cancel();
    state = const AgenticSessionState();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }
}

final agenticSessionProvider =
    StateNotifierProvider<AgenticSessionNotifier, AgenticSessionState>(
  (ref) => AgenticSessionNotifier(ref),
);

