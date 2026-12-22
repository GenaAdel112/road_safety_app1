# RoadSafety App — Code Guide

A short, presentation-friendly guide explaining how the Flutter app and Node.js/MongoDB backend fit together, where threads are used, and where to make common edits quickly.

---

## 1. Folder Structure

### Flutter App (`lib/`)
| Folder | What lives here |
|---|---|
| `lib/main.dart` | App entry point. Initializes `AppState`, restores session, and wraps `MaterialApp` in a `ValueListenableBuilder` so only theme/language changes rebuild the whole app. |
| `lib/config/api_config.dart` | Single place for backend URL (`defaultProductionUrl`), AI server URL, and request timeouts. |
| `lib/theme/` | `app_colors.dart`, `app_text_styles.dart`, `app_theme.dart` — all colors, fonts, and light/dark themes. |
| `lib/constants/` | `app_assets.dart` (image/model paths), `app_dimensions.dart` (padding/radii). |
| `lib/l10n/app_strings.dart` | Shared English / Arabic strings and `AppStrings.byBool(ar, en, arText)`. |
| `lib/routes/app_routes.dart` | Named routes table and `onGenerateRoute` switch. |
| `lib/models/` | Plain Dart models (`UserModel`, `HazardModel`, `CommunityPostModel`, `NotificationModel`, `RoutePlaceModel`, `FaqItemModel`). |
| `lib/state/app_state.dart` | App state (`ChangeNotifier`), session restore, settings, cached lists, and in-flight request deduplication. |
| `lib/data/` | `api_client.dart` (reusable pooled `HttpClient` + gzip), `api_road_safety_repository.dart` (API-to-model mapping), `mock_data.dart` (offline starter data). |
| `lib/services/` | `google_maps_service.dart` (GPS + Nominatim + OSRM with TTL cache), `route_hazard_graph.dart` (shortest safe route Dijkstra graph), `offline_yolo_detector.dart` (on-device YOLO11n ONNX), `deployment_ai_service.dart`, `local_storage_service.dart`, `fcm_service.dart`, `hazard_alert_sound.dart`. |
| `lib/utils/` | `background_executor.dart` (single reused worker isolate), `app_feedback.dart` (floating top banners + error mapping), `app_validators.dart`, `media_picker_helper.dart`. |
| `lib/widgets/` | Reusable UI pieces: `camera_preview_surface.dart`, `map_filter_bar.dart`, `app_asset_image.dart`, `community_post_card.dart`, `hazard_pin_widget.dart`, `app_buttons.dart`, `auth_helpers.dart`, etc. |
| `lib/screens/` | Organized by feature: `onboarding/`, `auth/`, `main/`, `community/`, `map/`, `dashboard/`, `notifications/`, `profile/`. |

### Backend (`backend/src/`)
| Folder | What lives here |
|---|---|
| `backend/api/index.js` | Vercel serverless entry point (reuses cached MongoDB connection). |
| `backend/server.js` | Local development entry point. |
| `backend/src/app.js` | Express setup, security headers, CORS, JSON parser, async gzip, route mounting. |
| `backend/src/config/` | `db.js` (single cached MongoDB connection), `constants.js` (enums, rules, pagination). |
| `backend/src/middleware/` | `auth.js` (JWT + single-session check with `.lean()`), `security.js` (headers + rate limiter), `error.js`. |
| `backend/src/models/` | 13 Mongoose schemas with indexes (including `2dsphere` for geo queries). |
| `backend/src/routes/` | Express endpoints (`auth`, `hazards`, `posts`, `reports`, `resolution-requests`, `user-routes`, `detection`, `notifications`, `faqs`). |
| `backend/src/services/` | Business logic: `hazard.service.js`, `detection.service.js`, `notification.service.js`, `socialAuth.service.js`, `email.service.js`. |
| `backend/src/utils/` | `http.js`, `validators.js`, `cache.js` (bounded TTL cache), `geoPlugin.js`. |

---

## 2. How Data Flows (Screen → API → Database)

```text
Screen (e.g. CommunityScreen)
  → calls AppState.refreshCommunityFeed()
  → AppState checks 10s freshness + in-flight dedupe
  → calls ApiRoadSafetyRepository.fetchPosts()
  → calls ApiClient.get('/api/posts')  [pooled HttpClient + gzip + Bearer JWT]
  → Express router (backend/src/routes/posts.routes.js)
  → authenticate middleware (verifies JWT + activeSessionId with .lean())
  → Post.find(...).sort(...).populate(...).lean()  [uses MongoDB compound index]
  → Reaction.aggregate + Reaction.find in parallel (Promise.all)
  → JSON (gzip compressed) → BackgroundExecutor.decodeJsonMap()
  → mapped to List<CommunityPostModel> → notifyListeners() → UI updates
```

---

## 3. Where Threads / Isolates Are Used (and Why)

| Location | Mechanism | Why it runs off the UI thread |
|---|---|---|
| `lib/utils/background_executor.dart` | **1 persistent reusable Dart `Isolate`** | Reused across calls so we never pay isolate-spawn cost per frame or request. |
| `lib/services/offline_yolo_detector.dart` | `BackgroundExecutor.computeReused(...)` | YUV420/BGRA8888 → Float32 tensor preprocessing, image resize, and JPEG encoding are CPU-heavy. |
| `lib/services/offline_yolo_detector.dart` | `OrtSession.runAsync(...)` | ONNX Runtime runs YOLO11n inference natively on background threads. |
| `lib/data/api_client.dart` | `BackgroundExecutor.decodeJsonMap(...)` | Only offloads `jsonDecode` when response length >= 2,048 chars. |
| `lib/services/deployment_ai_service.dart` | Regular `async` `HttpClient` (NO isolate) | Network I/O is non-blocking on Dart's event loop — spawning an isolate only wastes time. |
| `backend/src/app.js` | `zlib.gzip(...)` async callback | Uses libuv's thread pool so Node's event loop isn't blocked during compression. |

**Why not create a new isolate per frame?** Spawning an isolate costs memory and milliseconds every time. Reusing one worker keeps live camera scanning smooth and prevents memory spikes.

---

## 4. Where to Edit Common Things

| Want to change... | File to edit |
|---|---|
| App colors | `lib/theme/app_colors.dart` |
| Font sizes / text styles | `lib/theme/app_text_styles.dart` |
| Spacing / border radii | `lib/constants/app_dimensions.dart` |
| Backend API URL | `lib/config/api_config.dart` (`defaultProductionUrl`) |
| Map & Community filter chips | `lib/widgets/map_filter_bar.dart` |
| Camera preview layout or error UI | `lib/widgets/camera_preview_surface.dart` |
| Floating top toast duration / style | `lib/utils/app_feedback.dart` |
| AI confidence threshold | `lib/services/deployment_ai_service.dart` & `backend/src/config/constants.js` |
| GPS accuracy / search radius | `lib/services/google_maps_service.dart` |
| Add a new screen/route | Create file in `lib/screens/...` and register in `lib/routes/app_routes.dart` |
| MongoDB indexes or fields | `backend/src/models/<Model>.js` |
| Auth / OTP / rate limits | `backend/src/routes/auth.routes.js` & `backend/src/middleware/security.js` |

---

## 5. 10 Likely Presentation Questions & Answers

1. **How does the app avoid rebuilding the whole UI on every update?**
   `MaterialApp` only listens to `appShellConfigRevision` (theme/language changes) instead of all of `AppState`.
2. **How do you prevent duplicate API calls when users tap tabs rapidly?**
   `AppState` keeps a 10-second freshness timestamp and coalesces concurrent calls using `_inFlightFeed`, `_inFlightHazards`, `_inFlightNotifications`, and `_inFlightDashboard`.
3. **How do you run AI detection fast without freezing the camera?**
   Both Map and Dashboard use `startImageStream` with an in-flight guard, preprocess frames on one reused worker isolate (`BackgroundExecutor`), run ONNX inference with `runAsync`, and encode JPEG **only** when a hazard is confirmed.
4. **Why did you remove `google_maps_flutter`?**
   The app renders maps using `flutter_map` + `latlong2` (OpenStreetMap). `google_maps_flutter` was only imported for its `LatLng` class, pulling in the entire native Google Maps SDK for no reason.
5. **How does the backend handle nearby hazard searches quickly?**
   Every `Hazard` stores a GeoJSON `Point` via `geoPlugin.js` with a **`2dsphere` index**. `GET /api/hazards/nearby` queries `$near` directly against that index.
6. **What is `.lean()` in Mongoose and why did you use it?**
   `.lean()` returns plain JavaScript objects instead of full Mongoose Documents (with getters/setters/change-tracking), making read endpoints and auth middleware significantly faster and lighter in memory.
7. **How did you fix the slow `/api/auth/social/accounts` response?**
   It was returning 436 KB of inline base64 `profileImage` strings for just 5 users (~12 seconds). Excluding `profileImage` by default (with optional `?includeImages=true`) shrinks it dramatically while keeping the endpoint compatible.
8. **How does route selection balance distance and road safety?**
   `GoogleMapsService.fetchDirections` fetches up to 3 real OSRM routes sorted shortest-first. `RouteHazardGraph` measures perpendicular distance from each hazard to every route segment, applies a modest hazard penalty, and penalizes detours longer than 1.25× the shortest route.
9. **How do you protect the backend against abuse and slow external APIs?**
   `security.js` adds standard security headers and fixed-window rate limits on `/login`, `/register`, and `/forgot-password/*`. `socialAuth.service.js` wraps external `fetch()` calls with `AbortSignal.timeout(8000)` and 1 retry on 5xx errors.
10. **What happens to camera and model resources when the user leaves the Map tab?**
    `MainMapScreen` stops the image stream, disposes the `CameraController`, calls `OfflineYoloDetector.releaseModel()`, cancels the GPS subscription, and ends the detection session.

---

## 6. 5 Small Live Edits to Practice

1. **Change the primary yellow accent color:** open `lib/theme/app_colors.dart`, change `AppColors.primary`, hot-reload, and watch buttons/route/chips update everywhere.
2. **Make floating top toasts stay 1 second longer:** open `lib/utils/app_feedback.dart`, change `Duration(milliseconds: 2400)` to `3400` in `showSuccess` / `showInfo`.
3. **Adjust the "Near me" filter radius from 5 km to 2 km:** update `5000` → `2000` in `lib/screens/map/main_map_screen.dart`, `alert_screen.dart`, and `community_screen.dart`.
4. **Raise the AI confidence threshold from 55% to 70%:** change `confThreshold = 0.55` to `0.70` in `lib/services/deployment_ai_service.dart` (and `minConfidence` in `backend/src/config/constants.js`).
5. **Change the FAQ cache TTL from 5 minutes to 1 minute:** edit `FAQS_TTL_MS` in `backend/src/routes/faqs.routes.js`.
