import 'package:road_safety_app/data/mock_data.dart';
import 'package:road_safety_app/models/community_post_model.dart';
import 'package:road_safety_app/models/faq_item_model.dart';
import 'package:road_safety_app/models/hazard_model.dart';
import 'package:road_safety_app/models/notification_model.dart';
import 'package:road_safety_app/models/route_place_model.dart';
import 'package:road_safety_app/models/user_model.dart';


abstract class RoadSafetyRepository {
  UserModel getInitialUser();
  List<CommunityPostModel> getCommunityPosts();
  List<HazardModel> getHazards();
  List<HazardModel> getDashboardRecentDetections();
  List<NotificationModel> getNotifications();
  List<RoutePlaceModel> getRecentPlaces();
  List<FaqItemModel> getHelpFaqs();
}


class MockRoadSafetyRepository implements RoadSafetyRepository {
  const MockRoadSafetyRepository();

  @override
  UserModel getInitialUser() => MockData.defaultUser;

  @override
  List<CommunityPostModel> getCommunityPosts() =>
      List<CommunityPostModel>.from(MockData.initialPosts);

  @override
  List<HazardModel> getHazards() =>
      List<HazardModel>.from(MockData.initialHazards);

  @override
  List<HazardModel> getDashboardRecentDetections() =>
      List<HazardModel>.from(MockData.dashboardRecentDetections);

  @override
  List<NotificationModel> getNotifications() =>
      List<NotificationModel>.from(MockData.initialNotifications);

  @override
  List<RoutePlaceModel> getRecentPlaces() =>
      List<RoutePlaceModel>.from(MockData.recentPlaces);

  @override
  List<FaqItemModel> getHelpFaqs() => List<FaqItemModel>.from(MockData.helpFaqs);
}


