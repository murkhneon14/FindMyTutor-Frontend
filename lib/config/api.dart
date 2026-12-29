class ApiConfig {
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://fmt-backend-new.onrender.com',
  );

  // ==========================================
  // Message Central OTP Auth endpoints
  // ==========================================

  /// Send OTP to phone number via Message Central
  static String get sendOtp => '$baseUrl/api/auth/send-otp';

  /// Verify OTP and authenticate (login or register)
  static String get verifyOtp => '$baseUrl/api/auth/verify-otp';

  /// Complete registration for new users after OTP verification
  static String get completeRegistration =>
      '$baseUrl/api/auth/complete-registration';

  /// Check if phone number is already registered
  static String get checkPhone => '$baseUrl/api/auth/check-phone';

  /// Update user profile (name)
  static String get updateProfile => '$baseUrl/api/auth/update-profile';

  /// Update user email (optional)
  static String get updateEmail => '$baseUrl/api/auth/update-email';

  // ==========================================
  // Legacy Auth endpoints (DEPRECATED)
  // ==========================================

  static String get authenticate => '$baseUrl/api/auth/authenticate';
  static String get register => '$baseUrl/api/auth/register';
  static String get login => '$baseUrl/api/auth/login';

  // ==========================================
  // Profile endpoints
  // ==========================================

  static String get studentProfile => '$baseUrl/api/auth/student-profile';
  static String get teacherProfile => '$baseUrl/api/auth/teacher-profile';
  static String get updateStudentProfile => '$baseUrl/api/auth/student-profile';
  static String get updateTeacherProfile => '$baseUrl/api/auth/teacher-profile';
  static String get me => '$baseUrl/api/auth/me';

  // Search endpoints
  static String get nearbyTeachers => '$baseUrl/api/auth/nearby-teachers';
  static String get nearbyStudents => '$baseUrl/api/auth/nearby-students';
  static String get allTeachers => '$baseUrl/api/auth/all-teachers';
  static String get allStudents => '$baseUrl/api/auth/all-students';
  static String get searchBySubject => '$baseUrl/api/auth/search-by-subject';
  static String teacherProfileById(String id) =>
      '$baseUrl/api/auth/teacher-profile/$id';
  static String studentProfileById(String id) =>
      '$baseUrl/api/auth/student-profile/$id';

  // Quick Request Panel
  static String get quickRequests => '$baseUrl/api/requests';
  static String get myQuickRequests => '$quickRequests/mine';
  static String get matchingQuickRequests => '$quickRequests/matching';
  static String get quickRequestAlerts => '$quickRequests/alerts';
  static String quickRequestResponses(String requestId) =>
      '$quickRequests/$requestId/responses';
  static String quickRequestRespond(String requestId) =>
      '$quickRequests/$requestId/respond';
  static String quickRequestChat(String requestId) =>
      '$quickRequests/$requestId/chat';
  static String quickRequestAcceptTeacher(String requestId, String teacherId) =>
      '$quickRequests/$requestId/accept/$teacherId';
  static String quickRequestClose(String requestId) =>
      '$quickRequests/$requestId/close';
  static String quickRequestAlertRead(String alertId) =>
      '$quickRequestAlerts/$alertId/read';

  static String get updateLocation =>
      '$baseUrl/api/auth/update-location'; // legacy
  static String get updateTeacherLocation =>
      '$baseUrl/api/auth/update-teacher-location';
  static String get updateStudentLocation =>
      '$baseUrl/api/auth/update-student-location';

  // Chat endpoints
  static String get chatBase => '$baseUrl/api/chat';
  static String get chatCreate => '$baseUrl/api/chat/create';
  static String chatUser(String userId) => '$baseUrl/api/chat/user/$userId';
  static String chatMessages(String chatId) =>
      '$baseUrl/api/chat/$chatId/messages';
  static String get chatSendMessage => '$baseUrl/api/chat/message';
  static String get chatMarkAsRead => '$baseUrl/api/chat/read';
  static String chatDelete(String chatId) => '$baseUrl/api/chat/$chatId';

  // Socket.IO endpoint
  static String get socketUrl => baseUrl;

  // Subscription endpoints
  static String get subscriptionPlans => '$baseUrl/api/subscription/plans';
  static String get subscriptionCreate => '$baseUrl/api/subscription/create';
  static String get subscriptionVerify => '$baseUrl/api/subscription/verify';
  static String subscriptionStatus(String userId) =>
      '$baseUrl/api/subscription/status/$userId';
  static String get subscriptionCancel => '$baseUrl/api/subscription/cancel';

  // Apple in-app purchase, account deletion and moderation.
  // Request and response formats: docs/IOS_BACKEND_API.md
  static String get applePurchaseVerify => '$baseUrl/api/iap/apple/verify';
  static String get deleteAccount => '$baseUrl/api/auth/account';
  static String get moderationReport => '$baseUrl/api/moderation/reports';
  static String get moderationBlocks => '$baseUrl/api/moderation/blocks';
  static String moderationBlock(String userId) => '$moderationBlocks/$userId';

  // Banner endpoints
  static String get bannersNearby => '$baseUrl/api/banners/nearby';
  static String bannerImpression(String id) =>
      '$baseUrl/api/banners/$id/impression';
  static String bannerClick(String id) => '$baseUrl/api/banners/$id/click';

  // Teacher Verification endpoints
  static String get teacherVerificationStatus =>
      '$baseUrl/api/teacher-verification';
  static String teacherVerificationUpload(String documentType) =>
      '$baseUrl/api/teacher-verification/documents/$documentType';
  static String get teacherVerificationSubmit =>
      '$baseUrl/api/teacher-verification/submit';
  static String teacherVerificationDownload(String documentType) =>
      '$baseUrl/api/teacher-verification/documents/$documentType/file';
  // Boost Profile endpoints
  static String get boostPricing => '$baseUrl/api/boost/pricing';
  static String get boostStatus => '$baseUrl/api/boost/status';
  static String get boostCreateOrder => '$baseUrl/api/boost/create-order';
  static String get boostVerify => '$baseUrl/api/boost/verify';

  // Tutor Account Payment & Analytics Hub endpoints
  static String get tutorBillingOverview =>
      '$baseUrl/api/tutor/billing-overview';
  static String get tutorSubscriptionCreateOrder =>
      '$baseUrl/api/tutor/subscription/create-order';
  static String get tutorSubscriptionVerify =>
      '$baseUrl/api/tutor/subscription/verify';
  static String get tutorProfileViews => '$baseUrl/api/tutor/profile-views';
  static String get tutorStudentAlerts => '$baseUrl/api/tutor/student-alerts';
  static String tutorStudentAlertRead(String alertId) =>
      '$baseUrl/api/tutor/student-alerts/$alertId/read';
  static String get tutorRedeemAd => '$baseUrl/api/tutor/redeem-ad';

  // Spaces endpoints
  static String get spacesPublic => '$baseUrl/api/spaces';
  static String get spacesMe => '$baseUrl/api/spaces/me';
  static String get portfolioPassCreateOrder =>
      '$baseUrl/api/spaces/portfolio-pass/create-order';
  static String get portfolioPassVerify =>
      '$baseUrl/api/spaces/portfolio-pass/verify';
  static String get spacesUploadImage => '$baseUrl/api/spaces/upload-image';
  static String spaceByUserId(String userId) => '$baseUrl/api/spaces/$userId';
}
