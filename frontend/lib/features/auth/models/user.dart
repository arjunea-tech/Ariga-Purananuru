/// The `user` object returned by `/api/login`, `/api/register` and `/api/me`.
class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.role,
    this.username,
    this.email,
    this.tenantId,
    this.dob,
    this.avatar,
    this.tenantName,
  });

  final int id;
  final String name;
  final String role;
  final String? username;
  final String? email;
  final int? tenantId;
  final String? dob;
  final String? avatar;

  /// `tenant.tenant_name`: the student's school, shown on the profile.
  final String? tenantName;

  bool get isStudent => role == 'student';

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
        id: (json['id'] as num).toInt(),
        name: json['name'] as String? ?? '',
        role: json['role'] as String? ?? 'student',
        username: json['username'] as String?,
        email: json['email'] as String?,
        tenantId: (json['tenant_id'] as num?)?.toInt(),
        dob: json['dob'] as String?,
        avatar: json['avatar'] as String?,
        tenantName: (json['tenant'] is Map ? (json['tenant'] as Map)['tenant_name'] : json['tenant_name']) as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'role': role,
        'username': username,
        'email': email,
        'tenant_id': tenantId,
        'dob': dob,
        'avatar': avatar,
        'tenant_name': tenantName,
      };

  AppUser copyWith({String? name, String? email, String? avatar}) => AppUser(
        id: id,
        name: name ?? this.name,
        role: role,
        username: username,
        email: email ?? this.email,
        tenantId: tenantId,
        dob: dob,
        avatar: avatar ?? this.avatar,
        tenantName: tenantName,
      );
}

/// A successful login or registration.
class AuthSession {
  const AuthSession({required this.token, required this.user, this.tenantCode});

  final String token;
  final AppUser user;
  final String? tenantCode;

  factory AuthSession.fromJson(Map<String, dynamic> json) => AuthSession(
        token: json['access_token'] as String,
        user: AppUser.fromJson(json['user'] as Map<String, dynamic>),
        tenantCode: json['tenant_code'] as String?,
      );
}
