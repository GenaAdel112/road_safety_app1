
class UserModel {
  const UserModel({
    required this.fullName,
    required this.email,
    required this.phoneNumber,
    required this.dateOfBirth,
    required this.city,
    required this.password,
    this.avatarAssetPath,
    this.score = 259,
    this.monthlyVerified = 12,
    this.monthlyProgress = 0.82,
    this.postsCount = 24,
    this.likesLabel = '2.3k',
    this.approvedCount = 128,
  });

  final String fullName;
  final String email;
  final String phoneNumber;
  final String dateOfBirth;
  final String city;
  final String password;
  final String? avatarAssetPath;
  final int score;
  final int monthlyVerified;
  final double monthlyProgress;
  final int postsCount;
  final String likesLabel;
  final int approvedCount;

  UserModel copyWith({
    String? fullName,
    String? email,
    String? phoneNumber,
    String? dateOfBirth,
    String? city,
    String? password,
    String? avatarAssetPath,
    bool clearAvatar = false,
    int? score,
    int? monthlyVerified,
    double? monthlyProgress,
    int? postsCount,
    String? likesLabel,
    int? approvedCount,
  }) {
    return UserModel(
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      dateOfBirth: dateOfBirth ?? this.dateOfBirth,
      city: city ?? this.city,
      password: password ?? this.password,
      avatarAssetPath:
          clearAvatar ? null : (avatarAssetPath ?? this.avatarAssetPath),
      score: score ?? this.score,
      monthlyVerified: monthlyVerified ?? this.monthlyVerified,
      monthlyProgress: monthlyProgress ?? this.monthlyProgress,
      postsCount: postsCount ?? this.postsCount,
      likesLabel: likesLabel ?? this.likesLabel,
      approvedCount: approvedCount ?? this.approvedCount,
    );
  }
}
