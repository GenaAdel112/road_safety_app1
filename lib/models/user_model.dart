
class UserModel {
  const UserModel({
    this.id = '',
    required this.fullName,
    required this.email,
    required this.phoneNumber,
    required this.dateOfBirth,
    required this.city,
    required this.password,
    this.avatarAssetPath,
    this.score = 0,
    this.monthlyVerified = 0,
    this.monthlyProgress = 0.0,
    this.postsCount = 0,
    this.likesLabel = '0',
    this.approvedCount = 0,
    this.hasPassword = true,
  });

  final String id;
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
  final bool hasPassword;

  UserModel copyWith({
    String? id,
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
    bool? hasPassword,
  }) {
    return UserModel(
      id: id ?? this.id,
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
      hasPassword: hasPassword ?? this.hasPassword,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'fullName': fullName,
        'email': email,
        'phoneNumber': phoneNumber,
        'dateOfBirth': dateOfBirth,
        'city': city,
        'avatarAssetPath': avatarAssetPath,
        'score': score,
        'monthlyVerified': monthlyVerified,
        'monthlyProgress': monthlyProgress,
        'postsCount': postsCount,
        'likesLabel': likesLabel,
        'approvedCount': approvedCount,
        'hasPassword': hasPassword,
      };

  factory UserModel.fromJson(Map<String, dynamic> j) => UserModel(
        id: (j['id'] ?? '').toString(),
        fullName: (j['fullName'] ?? 'Your Name').toString(),
        email: (j['email'] ?? '').toString(),
        phoneNumber: (j['phoneNumber'] ?? '').toString(),
        dateOfBirth: (j['dateOfBirth'] ?? '').toString(),
        city: (j['city'] ?? 'Aswan').toString(),
        password: '',
        avatarAssetPath: j['avatarAssetPath']?.toString(),
        score: (j['score'] as num?)?.toInt() ?? 0,
        monthlyVerified: (j['monthlyVerified'] as num?)?.toInt() ?? 0,
        monthlyProgress: (j['monthlyProgress'] as num?)?.toDouble() ?? 0.0,
        postsCount: (j['postsCount'] as num?)?.toInt() ?? 0,
        likesLabel: (j['likesLabel'] ?? '0').toString(),
        approvedCount: (j['approvedCount'] as num?)?.toInt() ?? 0,
        hasPassword: j['hasPassword'] is bool ? j['hasPassword'] as bool : true,
      );
}

