/// Represents the active FocusPath session (authenticated Supabase account or Guest Mode).
class AuthAccount {
  const AuthAccount({
    required this.name,
    required this.email,
    required this.isGuest,
    this.userId,
    this.username = '',
    this.accessToken,
    this.refreshToken,
  });

  factory AuthAccount.guest() => const AuthAccount(
        name: 'Guest',
        email: '',
        isGuest: true,
      );

  factory AuthAccount.fromStorageJson(
    Map<String, dynamic> json, {
    String? accessToken,
    String? refreshToken,
  }) {
    return AuthAccount(
      name: (json['name'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      isGuest: json['isGuest'] == true,
      userId: json['userId']?.toString(),
      username: (json['username'] ?? '').toString(),
      accessToken: accessToken,
      refreshToken: refreshToken,
    );
  }

  final String name;
  final String email;
  final bool isGuest;
  final String? userId;
  final String username;
  final String? accessToken;
  final String? refreshToken;

  bool get isAuthenticated =>
      !isGuest &&
      userId != null &&
      userId!.isNotEmpty &&
      accessToken != null &&
      accessToken!.isNotEmpty;

  Map<String, dynamic> toStorageJson() => {
        'name': name,
        'email': email,
        'isGuest': isGuest,
        'userId': userId,
        'username': username,
      };

  AuthAccount copyWith({
    String? name,
    String? email,
    bool? isGuest,
    String? userId,
    String? username,
    String? accessToken,
    String? refreshToken,
  }) {
    return AuthAccount(
      name: name ?? this.name,
      email: email ?? this.email,
      isGuest: isGuest ?? this.isGuest,
      userId: userId ?? this.userId,
      username: username ?? this.username,
      accessToken: accessToken ?? this.accessToken,
      refreshToken: refreshToken ?? this.refreshToken,
    );
  }
}
