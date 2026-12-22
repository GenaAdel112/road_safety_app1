import 'package:flutter/material.dart';
import 'package:road_safety_app/l10n/app_strings.dart';

class HazardModel {
  const HazardModel({
    required this.id,
    required this.type,
    required this.severityLabel,
    required this.distanceText,
    required this.location,
    required this.confidencePercent,
    required this.verificationSource,
    required this.resolutionStatus,
    required this.mapPosition,
    this.typeAr,
    this.severityLabelAr,
    this.distanceTextAr,
    this.locationAr,
    this.verificationSourceAr,
    this.resolutionStatusAr,
    this.descriptionAr,
    this.isHighSeverity = false,
    this.isConfirmed = true,
    this.isFavorite = false,
    this.description = '',
    this.imageAssetPath,
    this.latitude = 24.0889,
    this.longitude = 32.8998,
    this.modelName,
    this.postId,
  });

  final String id;
  final String type;
  final String severityLabel;
  final String distanceText;
  final String location;
  final int confidencePercent;
  final String verificationSource;
  final String resolutionStatus;
  final Offset mapPosition;
  final String? typeAr;
  final String? severityLabelAr;
  final String? distanceTextAr;
  final String? locationAr;
  final String? verificationSourceAr;
  final String? resolutionStatusAr;
  final String? descriptionAr;
  final bool isHighSeverity;
  final bool isConfirmed;
  final bool isFavorite;
  final String description;
  final String? imageAssetPath;
  final double latitude;
  final double longitude;
  final String? modelName;
  final String? postId;

  String localizedType(bool ar) =>
      ar ? (typeAr ?? AppStrings.hazardType(ar, type)) : type;

  String localizedSeverity(bool ar) => ar
      ? (severityLabelAr ?? AppStrings.severityLabel(ar, severityLabel))
      : severityLabel;

  String localizedDistance(bool ar) =>
      ar ? (distanceTextAr ?? AppStrings.distanceText(ar, distanceText)) : distanceText;

  String localizedLocation(bool ar) =>
      ar ? (locationAr ?? AppStrings.locationLabel(ar, location)) : location;

  String localizedVerificationSource(bool ar) => ar
      ? (verificationSourceAr ??
          AppStrings.verificationSource(ar, verificationSource))
      : verificationSource;

  String localizedResolutionStatus(bool ar) => ar
      ? (resolutionStatusAr ??
          AppStrings.resolutionStatus(ar, resolutionStatus))
      : resolutionStatus;

  String localizedDescription(bool ar) =>
      ar ? (descriptionAr ?? description) : description;

  HazardModel copyWith({
    bool? isConfirmed,
    bool? isFavorite,
    String? resolutionStatus,
    String? resolutionStatusAr,
  }) {
    return HazardModel(
      id: id,
      type: type,
      severityLabel: severityLabel,
      distanceText: distanceText,
      location: location,
      confidencePercent: confidencePercent,
      verificationSource: verificationSource,
      resolutionStatus: resolutionStatus ?? this.resolutionStatus,
      mapPosition: mapPosition,
      typeAr: typeAr,
      severityLabelAr: severityLabelAr,
      distanceTextAr: distanceTextAr,
      locationAr: locationAr,
      verificationSourceAr: verificationSourceAr,
      resolutionStatusAr: resolutionStatusAr ?? this.resolutionStatusAr,
      descriptionAr: descriptionAr,
      isHighSeverity: isHighSeverity,
      isConfirmed: isConfirmed ?? this.isConfirmed,
      isFavorite: isFavorite ?? this.isFavorite,
      description: description,
      imageAssetPath: imageAssetPath,
      latitude: latitude,
      longitude: longitude,
      modelName: modelName,
      postId: postId,
    );
  }
}
