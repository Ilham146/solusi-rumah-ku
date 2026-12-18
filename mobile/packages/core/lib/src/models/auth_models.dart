class AuthUser {
  const AuthUser({
    required this.publicId,
    required this.name,
    required this.phone,
    required this.phoneVerified,
    this.email,
  });

  final String publicId;
  final String name;
  final String? email;
  final String phone;
  final bool phoneVerified;

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    return AuthUser(
      publicId: json['public_id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      email: json['email']?.toString(),
      phone: json['phone']?.toString() ?? '',
      phoneVerified: json['phone_verified'] == true,
    );
  }
}

class OtpDispatchResult {
  const OtpDispatchResult({
    required this.message,
    required this.ttlMinutes,
    this.channel,
    this.phone,
  });

  final String message;
  final int ttlMinutes;
  final String? channel;
  final String? phone;

  factory OtpDispatchResult.fromJson(Map<String, dynamic> json) {
    final user = json['user'];
    return OtpDispatchResult(
      message: json['message']?.toString() ?? '',
      ttlMinutes: (json['ttl_minutes'] as num?)?.toInt() ?? 5,
      channel: json['channel']?.toString(),
      phone: user is Map<String, dynamic> ? user['phone']?.toString() : null,
    );
  }
}

class AuthSession {
  const AuthSession({
    required this.token,
    required this.user,
  });

  final String token;
  final AuthUser user;

  factory AuthSession.fromJson(Map<String, dynamic> json) {
    return AuthSession(
      token: json['token']?.toString() ?? '',
      user: AuthUser.fromJson(json['user'] as Map<String, dynamic>),
    );
  }
}