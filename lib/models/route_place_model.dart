
class RoutePlaceModel {
  const RoutePlaceModel({
    required this.id,
    required this.title,
    required this.subtitle,
    this.titleAr,
    this.subtitleAr,
    this.statusNote,
    this.statusNoteAr,
    this.originLatitude,
    this.originLongitude,
    this.destinationLatitude,
    this.destinationLongitude,
    this.distanceMeters,
    this.durationSeconds,
  });

  final String id;
  final String title;
  final String subtitle;
  final String? titleAr;
  final String? subtitleAr;
  final String? statusNote;
  final String? statusNoteAr;
  final double? originLatitude;
  final double? originLongitude;
  final double? destinationLatitude;
  final double? destinationLongitude;
  final int? distanceMeters;
  final int? durationSeconds;

  String localizedTitle(bool ar) => ar ? (titleAr ?? title) : title;
  String localizedSubtitle(bool ar) => ar ? (subtitleAr ?? subtitle) : subtitle;
  String? localizedStatusNote(bool ar) =>
      ar ? (statusNoteAr ?? statusNote) : statusNote;
}

