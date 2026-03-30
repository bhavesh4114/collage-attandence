library geo_capture_app;

import 'dart:io';

import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:gallery_saver_plus/gallery_saver.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';

part 'pages/app_core_part.dart';
part 'pages/splash_screen_part.dart';
part 'pages/geo_capture_screen_part.dart';
part 'pages/gallery_preview_screen_part.dart';
part 'pages/settings_screen_part.dart';
part 'pages/help_center_screen_part.dart';
part 'pages/privacy_policy_screen_part.dart';
part 'pages/advertise_with_us_screen_part.dart';
part 'pages/add_form_screen_part.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const GeoCaptureApp());
}

