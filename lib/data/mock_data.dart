import 'package:flutter/material.dart';
import 'package:road_safety_app/constants/app_assets.dart';
import 'package:road_safety_app/models/community_post_model.dart';
import 'package:road_safety_app/models/faq_item_model.dart';
import 'package:road_safety_app/models/hazard_model.dart';
import 'package:road_safety_app/models/notification_model.dart';
import 'package:road_safety_app/models/route_place_model.dart';
import 'package:road_safety_app/models/user_model.dart';

class MockData {
  const MockData._();

  static const UserModel defaultUser = UserModel(
    fullName: 'Your Name',
    email: 'johndoe@example.com',
    phoneNumber: '+123 567 89000',
    dateOfBirth: '15 / 08 / 2002',
    city: 'Aswan',
    password: 'password123',
  );

  static const List<CommunityPostModel> initialPosts = [
    CommunityPostModel(
      id: 'post_1',
      authorInitials: 'OH',
      authorName: 'Omar Hassan',
      authorNameAr: 'عمر حسن',
      timeAgo: '8 min ago',
      timeAgoAr: 'منذ 8 دقائق',
      location: 'Nagaa Al Karur',
      locationAr: 'نجع الكرور',
      tag: 'Pothole',
      tagAr: 'حفرة',
      description:
          'Deep pothole in the right lane. Slow down before the pharmacy entrance.',
      descriptionAr:
          'حفرة عميقة في الحارة اليمنى. خفّف السرعة قبل مدخل الصيدلية.',
      likesCount: 24,
      approvesCount: 5,
      sharesCount: 8,
    ),
    CommunityPostModel(
      id: 'post_2',
      authorInitials: 'AI',
      authorName: 'RoadSafety AI',
      authorNameAr: 'ذكاء سلامة الطريق',
      timeAgo: '8 min ago',
      timeAgoAr: 'منذ 8 دقائق',
      location: 'Nagaa Al Karur',
      locationAr: 'نجع الكرور',
      tag: 'AI verified',
      tagAr: 'موثق بالذكاء',
      description:
          'A speed bump was verified by camera detection and vehicle vibration readings.',
      descriptionAr:
          'تم التحقق من وجود مطب صناعي عبر رصد الكاميرا وقراءات اهتزاز المركبة.',
      imageAssetPath: AppAssets.speedBumpSample,
      likesCount: 20,
      approvesCount: 1,
      sharesCount: 7,
      isLiked: false,
      isAiVerified: true,
    ),
    CommunityPostModel(
      id: 'post_3',
      authorInitials: 'RS',
      authorName: 'RoadSafety AI',
      authorNameAr: 'ذكاء سلامة الطريق',
      timeAgo: '24 min ago',
      timeAgoAr: 'منذ 24 دقيقة',
      location: 'Abbas Fareed',
      locationAr: 'عباس فريد',
      tag: 'AI verified',
      tagAr: 'موثق بالذكاء',
      description:
          'A pothole was verified by camera detection and vehicle vibration readings.',
      descriptionAr:
          'تم التحقق من وجود حفرة عبر رصد الكاميرا وقراءات اهتزاز المركبة.',
      likesCount: 14,
      approvesCount: 4,
      sharesCount: 3,
      isAiVerified: true,
    ),
  ];

  static const List<HazardModel> initialHazards = [
    HazardModel(
      id: 'RS-4819',
      type: 'Pothole',
      typeAr: 'حفرة',
      severityLabel: 'HIGH SEVERITY',
      severityLabelAr: 'خطورة عالية',
      distanceText: '180 m',
      distanceTextAr: '180 م',
      location: 'Nagaa Al Karur, Aswan',
      locationAr: 'نجع الكرور، أسوان',
      confidencePercent: 96,
      verificationSource: 'CNN + motion verified',
      verificationSourceAr: 'موثق بالرؤية الحاسوبية والحركة',
      resolutionStatus: 'Active · Unresolved',
      resolutionStatusAr: 'نشط · قيد المعالجة',
      mapPosition: Offset(0.50, 0.45),
      isHighSeverity: true,
      isConfirmed: true,
      isFavorite: true,
      description:
          'A pothole was verified by camera detection and vehicle vibration readings.',
      descriptionAr:
          'تم التحقق من وجود حفرة عبر رصد الكاميرا وقراءات اهتزاز المركبة.',
      imageAssetPath: AppAssets.speedBumpSample,
    ),
    HazardModel(
      id: 'RS-4820',
      type: 'Speed Bump',
      typeAr: 'مطب صناعي',
      severityLabel: 'HIGH SEVERITY',
      severityLabelAr: 'خطورة عالية',
      distanceText: '120 m',
      distanceTextAr: '120 م',
      location: 'Corniche El Nil, Aswan',
      locationAr: 'كورنيش النيل، أسوان',
      confidencePercent: 94,
      verificationSource: 'CNN + motion verified',
      verificationSourceAr: 'موثق بالرؤية الحاسوبية والحركة',
      resolutionStatus: 'Active · Unresolved',
      resolutionStatusAr: 'نشط · قيد المعالجة',
      mapPosition: Offset(0.58, 0.24),
      isHighSeverity: true,
      isConfirmed: true,
      isFavorite: true,
      description:
          'A speed bump was verified by camera detection and vehicle vibration readings.',
      descriptionAr:
          'تم التحقق من وجود مطب صناعي عبر رصد الكاميرا وقراءات اهتزاز المركبة.',
      imageAssetPath: AppAssets.speedBumpSample,
    ),
    HazardModel(
      id: 'RS-4817',
      type: 'Speed Bump',
      typeAr: 'مطب صناعي',
      severityLabel: 'MODERATE',
      severityLabelAr: 'خطورة متوسطة',
      distanceText: '340 m',
      distanceTextAr: '340 م',
      location: 'El - Safa · nearby',
      locationAr: 'الصفا · قريب منك',
      confidencePercent: 89,
      verificationSource: 'CNN + motion verified',
      verificationSourceAr: 'موثق بالرؤية الحاسوبية والحركة',
      resolutionStatus: 'Approved',
      resolutionStatusAr: 'معتمد',
      mapPosition: Offset(0.49, 0.65),
      isHighSeverity: false,
      isConfirmed: true,
      isFavorite: true,
      description:
          'A speed bump was verified by camera detection and vehicle vibration readings.',
      descriptionAr:
          'تم التحقق من وجود مطب صناعي عبر رصد الكاميرا وقراءات اهتزاز المركبة.',
    ),
  ];

  static const List<HazardModel> dashboardRecentDetections = [
    HazardModel(
      id: 'DET-1',
      type: 'Pothole',
      typeAr: 'حفرة',
      severityLabel: 'HIGH SEVERITY',
      severityLabelAr: 'خطورة عالية',
      distanceText: '180 m',
      distanceTextAr: '180 م',
      location: 'Nasr Road',
      locationAr: 'طريق النصر',
      confidencePercent: 96,
      verificationSource: 'CNN + motion verified',
      verificationSourceAr: 'موثق بالرؤية الحاسوبية والحركة',
      resolutionStatus: 'Approved',
      resolutionStatusAr: 'معتمد',
      mapPosition: Offset(0.50, 0.45),
      isHighSeverity: true,
      imageAssetPath: AppAssets.speedBumpSample,
    ),
    HazardModel(
      id: 'DET-2',
      type: 'Speed bump',
      typeAr: 'مطب صناعي',
      severityLabel: 'MODERATE',
      severityLabelAr: 'خطورة متوسطة',
      distanceText: '120 m',
      distanceTextAr: '120 م',
      location: 'Makram Ebeid',
      locationAr: 'مكرم عبيد',
      confidencePercent: 94,
      verificationSource: 'CNN + motion verified',
      verificationSourceAr: 'موثق بالرؤية الحاسوبية والحركة',
      resolutionStatus: 'Approved',
      resolutionStatusAr: 'معتمد',
      mapPosition: Offset(0.58, 0.24),
      isHighSeverity: false,
      imageAssetPath: AppAssets.speedBumpSample,
    ),
    HazardModel(
      id: 'DET-3',
      type: 'Speed bump',
      typeAr: 'مطب صناعي',
      severityLabel: 'MODERATE',
      severityLabelAr: 'خطورة متوسطة',
      distanceText: '240 m',
      distanceTextAr: '240 م',
      location: 'Abbas El Akkad',
      locationAr: 'عباس العقاد',
      confidencePercent: 88,
      verificationSource: 'CNN + motion verified',
      verificationSourceAr: 'موثق بالرؤية الحاسوبية والحركة',
      resolutionStatus: 'Pending',
      resolutionStatusAr: 'قيد الانتظار',
      mapPosition: Offset(0.49, 0.65),
      isHighSeverity: false,
      imageAssetPath: AppAssets.speedBumpSample,
    ),
  ];

  static const List<NotificationModel> initialNotifications = [
    NotificationModel(
      id: 'notif_1',
      title: 'Hazard approved',
      summary: 'Your pothole detection on Nasr Road was verified.',
      detailedBody:
          'Your pothole report on Nasr Road passed CNN vision checks and community driver confirmations. It is now pinned on the live hazard map for nearby drivers.',
      severityLabel: 'VERIFIED REPORT',
      relatedHazardTitle: 'Pothole · Nasr Road',
      relatedHazardMeta: '95% AI confidence · Approved',
      timeAgo: '5 min',
      category: NotificationCategory.approved,
    ),
    NotificationModel(
      id: 'notif_2',
      title: 'Safer route nearby',
      summary: 'A high-severity pothole was reported 180 m ahead.',
      detailedBody:
          'A high-severity pothole was verified 180 m ahead on Nagaa Al Karur. Consider switching to the parallel Corniche lane or reducing speed before the intersection.',
      severityLabel: 'HIGH DANGER',
      relatedHazardTitle: 'Pothole · Nagaa Al Karur',
      relatedHazardMeta: '96% AI confidence · 180 m',
      timeAgo: '12 min',
      category: NotificationCategory.routeAlert,
    ),
    NotificationModel(
      id: 'notif_3',
      title: 'New milestone',
      summary: 'Your reports have helped 500 nearby drivers.',
      detailedBody:
          'Your verified road hazard detections and community alerts have warned over 500 nearby drivers across Aswan this month, keeping your Impact Score growing.',
      severityLabel: 'DRIVER IMPACT',
      relatedHazardTitle: 'Score 259 · Level 8 Contributor',
      relatedHazardMeta: '12 verified hazards · 500+ drivers helped',
      timeAgo: '1 day',
      category: NotificationCategory.milestone,
    ),
  ];

  static const List<RoutePlaceModel> recentPlaces = [
    RoutePlaceModel(
      id: 'place_1',
      title: 'Shellal',
      titleAr: 'الشلال',
      subtitle: 'Sheyakhah Thalethah, Aswan 1',
      subtitleAr: 'الشياخة الثالثة، أسوان 1',
    ),
    RoutePlaceModel(
      id: 'place_2',
      title: 'Arab Academy for Science, Technology &...',
      titleAr: 'الأكاديمية العربية للعلوم والتكنولوجيا...',
      subtitle: 'El Sadat Road, Sheyakhah Oula, Aswan',
      subtitleAr: 'طريق السادات، الشياخة الأولى، أسوان',
    ),
    RoutePlaceModel(
      id: 'place_3',
      title: 'عيادة الدكتور احمد ابو النصر اسوان',
      titleAr: 'عيادة الدكتور أحمد أبو النصر - أسوان',
      subtitle: 'والاول, Sheyakhah Thaneyah, Aswan 1',
      subtitleAr: 'الأول، الشياخة الثانية، أسوان 1',
    ),
    RoutePlaceModel(
      id: 'place_4',
      title: 'Workers University Aswan Branch',
      titleAr: 'الجامعة العمالية فرع أسوان',
      subtitle: 'Sheyakhah Thaneyah, Aswan',
      subtitleAr: 'الشياخة الثانية، أسوان',
    ),
    RoutePlaceModel(
      id: 'place_5',
      title: 'الياباني لقطع غيار السيارات',
      titleAr: 'الياباني لقطع غيار السيارات',
      subtitle: "Doctor Abd Al Rady Hanafe', Sheyakhah Th...",
      subtitleAr: 'شارع د. عبد الراضي حنفي، الشياخة الثانية',
      statusNote: 'Open 24 hours',
      statusNoteAr: 'مفتوح 24 ساعة',
    ),
  ];

  static const List<FaqItemModel> helpFaqs = [
    FaqItemModel(
      question: 'How AI hazard detection works',
      answer:
          'RoadSafety combines a lightweight CNN vision model with accelerometer and gyroscope vibration patterns to spot potholes and unmarked speed bumps in real time.',
    ),
    FaqItemModel(
      question: 'Why detections need verification',
      answer:
          'Combining AI camera confidence with driver confirmations and sensor telemetry prevents false positives from shadows or harmless road markings.',
    ),
    FaqItemModel(
      question: 'Report incorrect hazard information',
      answer:
          'Tap any hazard pin on the Map or open the Report Hazard screen to submit updated location details or mark an obstruction as cleared.',
    ),
    FaqItemModel(
      question: 'Community safety guidelines',
      answer:
          'Only capture photos or submit manual reports when your vehicle is safely parked. RoadSafety alerts assist awareness and never replace road signs.',
    ),
  ];
}


