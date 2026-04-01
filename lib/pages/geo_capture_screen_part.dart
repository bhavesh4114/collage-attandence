part of geo_capture_app;

class GeoCaptureScreen extends StatefulWidget {
  const GeoCaptureScreen({super.key});

  @override
  State<GeoCaptureScreen> createState() => _GeoCaptureScreenState();
}

class _GeoCaptureScreenState extends State<GeoCaptureScreen> {
  static const String _imagePathKey = 'capture_image_path';
  static const String _latitudeKey = 'capture_latitude';
  static const String _longitudeKey = 'capture_longitude';
  static const String _altitudeKey = 'capture_altitude';
  static const String _capturedAtKey = 'capture_captured_at';
  static const String _locationTitleKey = 'capture_location_title';

  final ImagePicker _imagePicker = ImagePicker();

  String? _capturedImagePath;
  double? _latitude;
  double? _longitude;
  double? _altitude;
  DateTime? _capturedAt;
  String? _locationTitle;
  String _captureStatus = 'Tap camera to capture location';
  bool _isCapturing = false;
  bool _locationPermissionGranted = false;
  bool _isRequestingLocationPermission = false;
  bool _hasShownStartupAd = false;
  bool _isStartupAdVisible = false;
  DateTime? _selectedCaptureDate;

  @override
  void initState() {
    super.initState();
    _loadLastCapture();
    // _scheduleStartupAd(); // ad temporarily off
  }

  void _scheduleStartupAd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _hasShownStartupAd) {
        return;
      }
      _hasShownStartupAd = true;
      Future<void>.delayed(const Duration(milliseconds: 450), () {
        if (!mounted) {
          return;
        }
        _showStartupAdDialog();
      });
    });
  }

  Future<void> _showStartupAdDialog() async {
    if (!mounted) {
      return;
    }
    setState(() {
      _isStartupAdVisible = true;
    });
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (BuildContext context) {
          return const _StartupAdDialog();
        },
      );
    } finally {
      if (mounted) {
        setState(() {
          _isStartupAdVisible = false;
        });
      }
    }
  }

  Future<void> _loadLastCapture() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    String? storedPath = prefs.getString(_imagePathKey);
    if (storedPath != null && !File(storedPath).existsSync()) {
      storedPath = null;
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _capturedImagePath = storedPath;
      _latitude = prefs.getDouble(_latitudeKey);
      _longitude = prefs.getDouble(_longitudeKey);
      _altitude = prefs.getDouble(_altitudeKey);
      _locationTitle = prefs.getString(_locationTitleKey);

      final String? savedAt = prefs.getString(_capturedAtKey);
      _capturedAt = savedAt == null ? null : DateTime.tryParse(savedAt);
      if (_capturedAt != null) {
        _selectedCaptureDate = DateTime(
          _capturedAt!.year,
          _capturedAt!.month,
          _capturedAt!.day,
        );
      }

      if (_latitude != null && _longitude != null) {
        _captureStatus = 'Last capture loaded from local storage';
      }
    });
  }

  Future<void> _pickCameraDate() async {
    final DateTime now = DateTime.now();
    final DateTime initial = _selectedCaptureDate ?? _capturedAt ?? now;
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 10),
    );

    if (picked == null || !mounted) {
      return;
    }

    final DateTime baseTime = _capturedAt ?? now;
    final DateTime updated = DateTime(
      picked.year,
      picked.month,
      picked.day,
      baseTime.hour,
      baseTime.minute,
      baseTime.second,
      baseTime.millisecond,
      baseTime.microsecond,
    );

    setState(() {
      _selectedCaptureDate = DateTime(picked.year, picked.month, picked.day);
      _capturedAt = updated;
      _captureStatus = 'Selected date: ${_formatDate(picked)}';
    });

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_capturedAtKey, updated.toIso8601String());
  }

  DateTime _resolveCaptureDateTime() {
    final DateTime now = DateTime.now();
    final DateTime? selected = _selectedCaptureDate;
    if (selected == null) {
      return now;
    }
    return DateTime(
      selected.year,
      selected.month,
      selected.day,
      now.hour,
      now.minute,
      now.second,
      now.millisecond,
      now.microsecond,
    );
  }

  Future<void> _captureWithLocation() async {
    if (_isCapturing) {
      return;
    }

    if (!_locationPermissionGranted) {
      await _requestLocationPermissionFirst(fromCaptureTap: true);
      if (!_locationPermissionGranted) {
        if (mounted) {
          setState(() {
            _captureStatus = 'Please allow location permission first';
          });
          _showStatusSnack(_captureStatus);
        }
        return;
      }
    }

    setState(() {
      _isCapturing = true;
      _captureStatus = 'Capturing photo and fetching GPS...';
    });

    try {
      final XFile? photo = await _imagePicker.pickImage(
        source: ImageSource.camera,
        imageQuality: 95,
      );
      if (photo == null) {
        if (!mounted) {
          return;
        }
        setState(() {
          _captureStatus = 'Capture cancelled';
          _isCapturing = false;
        });
        return;
      }

      final Position position = await _getAccuratePosition();
      final Placemark? place = await _reverseGeocode(
        position.latitude,
        position.longitude,
      );
      final DateTime capturedAt = _resolveCaptureDateTime();
      final String savedImagePath = await _persistCapturedImage(photo.path);
      final String locationTitle = _buildLocationTitle(
        place: place,
        latitude: position.latitude,
        longitude: position.longitude,
      );

      await _saveCapture(
        imagePath: savedImagePath,
        latitude: position.latitude,
        longitude: position.longitude,
        altitude: position.altitude,
        capturedAt: capturedAt,
        locationTitle: locationTitle,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _capturedImagePath = savedImagePath;
        _latitude = position.latitude;
        _longitude = position.longitude;
        _altitude = position.altitude;
        _capturedAt = capturedAt;
        _selectedCaptureDate = DateTime(
          capturedAt.year,
          capturedAt.month,
          capturedAt.day,
        );
        _locationTitle = locationTitle;
        _captureStatus = 'Photo + location saved';
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _captureStatus = _friendlyError(error);
      });
    } finally {
      if (mounted) {
        setState(() {
          _isCapturing = false;
        });
      }
    }
  }

  Future<Position> _getAccuratePosition() async {
    final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw Exception('Location service is off. Please enable GPS.');
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw Exception('Please allow location permission first.');
    }

    return Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );
  }

  Future<void> _requestLocationPermissionFirst({
    bool fromCaptureTap = false,
  }) async {
    if (_isRequestingLocationPermission) {
      return;
    }
    _isRequestingLocationPermission = true;
    try {
    final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (!mounted) {
        return;
      }
      setState(() {
        _locationPermissionGranted = false;
        _captureStatus = 'Enable GPS first, then allow location permission';
      });
      if (fromCaptureTap) {
        _showStatusSnack(_captureStatus);
        await Geolocator.openLocationSettings();
      }
      return;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.deniedForever) {
      if (mounted) {
        setState(() {
          _locationPermissionGranted = false;
          _captureStatus =
              'Location permission permanently denied. Open app settings.';
        });
        if (fromCaptureTap) {
          _showStatusSnack(_captureStatus);
          await _askToOpenAppSettings();
        }
      }
      return;
    }

    final bool granted = permission == LocationPermission.whileInUse ||
        permission == LocationPermission.always;

    if (!mounted) {
      return;
    }

    setState(() {
      _locationPermissionGranted = granted;
      if (granted) {
        if (_latitude == null || _longitude == null) {
          _captureStatus = 'Location permission granted. You can capture now';
        }
      } else {
        _captureStatus = 'Please allow location permission first';
        if (fromCaptureTap) {
          _showStatusSnack(_captureStatus);
        }
      }
    });
    } finally {
      _isRequestingLocationPermission = false;
    }
  }

  Future<void> _askToOpenAppSettings() async {
    if (!mounted) {
      return;
    }
    final bool? shouldOpen = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Permission Needed'),
          content: const Text(
            'Camera capture with location needs location permission. Open app settings?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('No'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Open'),
            ),
          ],
        );
      },
    );
    if (shouldOpen == true) {
      await Geolocator.openAppSettings();
    }
  }

  void _showStatusSnack(String message) {
    if (!mounted || message.trim().isEmpty) {
      return;
    }
    final ScaffoldMessengerState? messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<Placemark?> _reverseGeocode(double latitude, double longitude) async {
    try {
      final List<Placemark> places = await placemarkFromCoordinates(
        latitude,
        longitude,
      );
      if (places.isEmpty) {
        return null;
      }
      return places.first;
    } catch (_) {
      return null;
    }
  }

  Future<String> _persistCapturedImage(String sourcePath) async {
    final Directory appDirectory = await getApplicationDocumentsDirectory();
    final Directory captureDirectory = Directory(
      '${appDirectory.path}${Platform.pathSeparator}captures',
    );
    if (!await captureDirectory.exists()) {
      await captureDirectory.create(recursive: true);
    }

    final String extension = _fileExtension(sourcePath);
    final String targetPath =
        '${captureDirectory.path}${Platform.pathSeparator}capture_${DateTime.now().millisecondsSinceEpoch}.$extension';
    final File copiedFile = await File(sourcePath).copy(targetPath);
    return copiedFile.path;
  }

  Future<void> _saveCapture({
    required String imagePath,
    required double latitude,
    required double longitude,
    required double altitude,
    required DateTime capturedAt,
    required String locationTitle,
  }) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_imagePathKey, imagePath);
    await prefs.setDouble(_latitudeKey, latitude);
    await prefs.setDouble(_longitudeKey, longitude);
    await prefs.setDouble(_altitudeKey, altitude);
    await prefs.setString(_capturedAtKey, capturedAt.toIso8601String());
    await prefs.setString(_locationTitleKey, locationTitle);
  }

  String _fileExtension(String path) {
    final int dotIndex = path.lastIndexOf('.');
    if (dotIndex == -1 || dotIndex == path.length - 1) {
      return 'jpg';
    }
    return path.substring(dotIndex + 1);
  }

  String _buildLocationTitle({
    required Placemark? place,
    required double latitude,
    required double longitude,
  }) {
    final List<String> parts = <String>[
      if ((place?.name ?? '').trim().isNotEmpty) place!.name!.trim(),
      if ((place?.subLocality ?? '').trim().isNotEmpty)
        place!.subLocality!.trim(),
      if ((place?.locality ?? '').trim().isNotEmpty) place!.locality!.trim(),
      if ((place?.administrativeArea ?? '').trim().isNotEmpty)
        place!.administrativeArea!.trim(),
      if ((place?.country ?? '').trim().isNotEmpty) place!.country!.trim(),
    ].toSet().toList();

    if (parts.isEmpty) {
      return 'Lat ${latitude.toStringAsFixed(4)}, Lon ${longitude.toStringAsFixed(4)}';
    }
    return parts.join(', ');
  }

  String _friendlyError(Object error) {
    final String message = error.toString().replaceFirst('Exception: ', '');
    if (message.trim().isEmpty) {
      return 'Unable to capture location';
    }
    return message;
  }

  String _formatCoordinate(double value, bool latitude) {
    final String suffix = latitude
        ? (value >= 0 ? 'N' : 'S')
        : (value >= 0 ? 'E' : 'W');
    return '${value.abs().toStringAsFixed(4)}° $suffix';
  }

  String _formatDate(DateTime dateTime) {
    const List<String> months = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[dateTime.month - 1]} ${dateTime.day}, ${dateTime.year}';
  }

  String _formatTime(DateTime dateTime) {
    final int hour24 = dateTime.hour;
    final int hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
    final String minute = dateTime.minute.toString().padLeft(2, '0');
    final String meridiem = hour24 >= 12 ? 'PM' : 'AM';
    return '${hour12.toString().padLeft(2, '0')}:$minute $meridiem';
  }

  String _utcOffsetLabel(Duration offset) {
    final String sign = offset.isNegative ? '-' : '+';
    final int hours = offset.inHours.abs();
    final int minutes = (offset.inMinutes.abs() % 60);
    return 'UTC$sign${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final String titleText = _locationTitle ?? 'Capture a photo to tag location';
    final String coordinateLine1 = _latitude == null
        ? '--'
        : _formatCoordinate(_latitude!, true);
    final String coordinateLine2 = _longitude == null
        ? '--'
        : _formatCoordinate(_longitude!, false);
    final String timestampLine1 =
        _capturedAt == null ? '--' : _formatDate(_capturedAt!);
    final String timestampLine2 = _capturedAt == null
        ? '--'
        : '${_formatTime(_capturedAt!)}\n${_utcOffsetLabel(_capturedAt!.timeZoneOffset)}';
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Container(
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF161C27) : const Color(0xFFF7F8FC),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  children: [
                    const _TopBar(),
                    Divider(
                      height: 1,
                      color: isDark
                          ? const Color(0xFF2A3140)
                          : const Color(0xFFE1E4EE),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                        child: Column(
                          children: [
                            _CameraSection(
                              onCaptureTap: _captureWithLocation,
                              onDateEditTap: _pickCameraDate,
                              selectedDateLabel: _selectedCaptureDate == null
                                  ? 'Edit Date'
                                  : _formatDate(_selectedCaptureDate!),
                              isCapturing: _isCapturing,
                              capturedImagePath: _capturedImagePath,
                            ),
                            const SizedBox(height: 24),
                            _LocationCard(
                              locationTitle: titleText,
                              coordinatesLine1: coordinateLine1,
                              coordinatesLine2: coordinateLine2,
                              timestampLine1: timestampLine1,
                              timestampLine2: timestampLine2,
                              statusText: _captureStatus,
                              latitude: _latitude,
                              longitude: _longitude,
                            ),
                          ],
                        ),
                      ),
                    ),
                    // if (!_isStartupAdVisible)
                    //   const Padding(
                    //     padding: EdgeInsets.fromLTRB(14, 0, 14, 10),
                    //     child: _MiniAdBanner(
                    //       title: 'Advertise With Us',
                    //       subtitle: 'Boost your brand reach in Geo Capture',
                    //       ctaLabel: 'Book Slot',
                    //     ),
                    //   ),
                    _BottomBar(
                      activeHome: true,
                      onGalleryTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => GalleryPreviewScreen(
                              capturedImagePath: _capturedImagePath,
                              locationTitle: titleText,
                              coordinatesLine1: coordinateLine1,
                              coordinatesLine2: coordinateLine2,
                              timestampLine1: timestampLine1,
                              timestampLine2: timestampLine2,
                              latitude: _latitude,
                              longitude: _longitude,
                            ),
                          ),
                        );
                      },
                      onSettingsTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const SettingsScreen(),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color accent = isDark ? const Color(0xFF8DACFF) : const Color(0xFF2A58D9);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Text(
            'Geo Capture',
            style: TextStyle(
              color: accent,
              fontWeight: FontWeight.w700,
              fontSize: 20,
            ),
          ),
          const Spacer(),
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: AppThemeController.toggleTheme,
            child: Padding(
              padding: EdgeInsets.all(4),
              child: Icon(
                isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
                color: accent,
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CameraSection extends StatelessWidget {
  const _CameraSection({
    required this.onCaptureTap,
    required this.onDateEditTap,
    required this.selectedDateLabel,
    required this.isCapturing,
    required this.capturedImagePath,
  });

  final VoidCallback onCaptureTap;
  final VoidCallback onDateEditTap;
  final String selectedDateLabel;
  final bool isCapturing;
  final String? capturedImagePath;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      height: 492,
      child: Stack(
        children: [
          Positioned.fill(
            bottom: 38,
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1A212E) : const Color(0xFFF2F3F7),
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: isDark
                        ? const Color(0x33000000)
                        : const Color(0x18000000),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const _StatusPill(),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: _CameraDateEditChip(
                            label: selectedDateLabel,
                            onTap: onDateEditTap,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: _CameraBody(
                      capturedImagePath: capturedImagePath,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Center(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onCaptureTap,
                onTapDown: (_) => onCaptureTap(),
                child: Container(
                  width: 78,
                  height: 78,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFF3F6DE4),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x3A2B57D0),
                        blurRadius: 20,
                        offset: Offset(0, 8),
                      ),
                    ],
                  ),
                  child: isCapturing
                      ? const Padding(
                          padding: EdgeInsets.all(24),
                          child: CircularProgressIndicator(
                            strokeWidth: 3,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(
                          Icons.camera_alt_rounded,
                          color: Colors.white,
                          size: 31,
                        ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CameraDateEditChip extends StatelessWidget {
  const _CameraDateEditChip({
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 170),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF2B3750) : const Color(0xFFDDE6FF),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: isDark ? const Color(0xFF4A5A7C) : const Color(0xFFB9C9F5),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.edit_calendar_rounded,
                size: 13,
                color: isDark ? const Color(0xFFC6D4F5) : const Color(0xFF315ECF),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color:
                        isDark ? const Color(0xFFE3EBFE) : const Color(0xFF284CA7),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill();

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF404754) : const Color(0xFF585E67),
        borderRadius: BorderRadius.circular(999),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.location_on, size: 12, color: Colors.white),
          SizedBox(width: 5),
          Text(
            'GPS ACTIVE',
            style: TextStyle(
              fontSize: 10,
              letterSpacing: 1,
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _CameraBody extends StatelessWidget {
  const _CameraBody({
    required this.capturedImagePath,
  });

  final String? capturedImagePath;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF131A26) : const Color(0xFF1A1D23),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Stack(
        children: [
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(15, 11, 15, 8),
                child: Row(
                  children: [
                    _dial(42, isDark),
                    const Spacer(),
                    Container(
                      width: 56,
                      height: 28,
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF0D1420)
                            : const Color(0xFF0F1117),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Icon(
                        Icons.lens_blur,
                        color: isDark
                            ? const Color(0xFF4B566A)
                            : const Color(0xFF2F353F),
                        size: 23,
                      ),
                    ),
                    const Spacer(),
                    _dial(34, isDark),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(4),
                      border:
                          Border.all(
                            color: isDark
                                ? const Color(0xFF323A47)
                                : const Color(0xFF282C34),
                            width: 2,
                          ),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xFF38414A),
                          Color(0xFF7D8188),
                          Color(0xFF545A61),
                        ],
                      ),
                    ),
                    child: Stack(
                      children: [
                        if (capturedImagePath == null ||
                            !File(capturedImagePath!).existsSync())
                          Positioned.fill(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(2),
                              child: Image.network(
                                'https://images.unsplash.com/photo-1464822759023-fed622ff2c3b?auto=format&fit=crop&w=1200&q=80',
                                fit: BoxFit.cover,
                                errorBuilder:
                                    (
                                      BuildContext context,
                                      Object error,
                                      StackTrace? stackTrace,
                                    ) => Container(
                                      decoration: const BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                          colors: <Color>[
                                            Color(0xFF38414A),
                                            Color(0xFF7D8188),
                                            Color(0xFF545A61),
                                          ],
                                        ),
                                      ),
                                    ),
                              ),
                            ),
                          ),
                        if (capturedImagePath != null &&
                            File(capturedImagePath!).existsSync())
                          Positioned.fill(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(2),
                              child: Image.file(
                                File(capturedImagePath!),
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                        const Positioned(
                          top: 7,
                          left: 7,
                          right: 7,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'REC  |  16:9',
                                style: TextStyle(
                                  color: Color(0xFFD9DDE3),
                                  fontSize: 8,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                'X1  MF  C',
                                style: TextStyle(
                                  color: Color(0xFFD4D7DA),
                                  fontSize: 8,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Positioned(
                          right: 8,
                          bottom: 6,
                          child: Text(
                            '1.88W',
                            style: TextStyle(
                              color: Color(0xFFDCE1E6),
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Positioned(
                          right: 0,
                          top: 0,
                          bottom: 0,
                          child: Container(
                            width: 20,
                            color: isDark
                                ? const Color(0x401A1F2B)
                                : const Color(0x30000000),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          Positioned(
            right: 6,
            top: 74,
            child: Column(
              children: [
                _sideControl(20, isDark),
                const SizedBox(height: 7),
                _sideControl(30, isDark),
                const SizedBox(height: 7),
                _sideControl(20, isDark),
                const SizedBox(height: 7),
                _sideControl(20, isDark),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _dial(double size, bool isDark) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isDark ? const Color(0xFF0B111D) : const Color(0xFF0E1117),
      ),
    );
  }

  Widget _sideControl(double size, bool isDark) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1D2430) : const Color(0xFF161A20),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isDark ? const Color(0xFF384456) : const Color(0xFF2A303A),
          width: 1,
        ),
      ),
      child: Icon(
        Icons.circle,
        size: size * 0.28,
        color: isDark ? const Color(0xFFA3AEBD) : const Color(0xFF7D8492),
      ),
    );
  }
}

class _LocationCard extends StatelessWidget {
  const _LocationCard({
    required this.locationTitle,
    required this.coordinatesLine1,
    required this.coordinatesLine2,
    required this.timestampLine1,
    required this.timestampLine2,
    required this.statusText,
    required this.latitude,
    required this.longitude,
  });

  final String locationTitle;
  final String coordinatesLine1;
  final String coordinatesLine2;
  final String timestampLine1;
  final String timestampLine2;
  final String statusText;
  final double? latitude;
  final double? longitude;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color cardColor =
        isDark ? const Color(0xFF1A212E) : const Color(0xFFE7E7EA);
    final Color labelColor =
        isDark ? const Color(0xFF94A1B8) : const Color(0xFF9AA0AA);
    final Color titleColor =
        isDark ? const Color(0xFFE1E8F6) : const Color(0xFF2E323A);
    final Color statusColor =
        isDark ? const Color(0xFF9AA6BD) : const Color(0xFF7A818C);

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'CURRENT LOCATION',
            style: TextStyle(
              color: labelColor,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.8,
              fontSize: 10,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            locationTitle,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: titleColor,
              height: 1.25,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 8),
          Text(
            statusText,
            style: TextStyle(
              color: statusColor,
              fontWeight: FontWeight.w500,
              fontSize: 11,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _DetailBox(
                  label: 'COORDINATES',
                  line1: coordinatesLine1,
                  line2: coordinatesLine2,
                  blueText: true,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _DetailBox(
                  label: 'TIMESTAMP',
                  line1: timestampLine1,
                  line2: timestampLine2,
                  blueText: false,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              height: 140,
              width: double.infinity,
              child: latitude != null && longitude != null
                  ? _ExactLocationMap(
                      latitude: latitude!,
                      longitude: longitude!,
                    )
                  : _mapFallback(isDark),
            ),
          ),
        ],
      ),
    );
  }


  Widget _mapFallback(bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF253044) : const Color(0xFFD8DCE3),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Center(
        child: Text(
          'Capture photo to load map',
          style: TextStyle(
            color: isDark ? const Color(0xFFA1ADC4) : const Color(0xFF727A86),
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}

class _ExactLocationMap extends StatefulWidget {
  const _ExactLocationMap({
    required this.latitude,
    required this.longitude,
    super.key,
  });

  final double latitude;
  final double longitude;

  @override
  State<_ExactLocationMap> createState() => _ExactLocationMapState();
}

class _ExactLocationMapState extends State<_ExactLocationMap> {
  late final MapController _mapController;

  @override
  void initState() {
    super.initState();
    _mapController = MapController();
  }

  @override
  void didUpdateWidget(covariant _ExactLocationMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final bool moved = oldWidget.latitude != widget.latitude ||
        oldWidget.longitude != widget.longitude;
    if (moved) {
      final LatLng point = LatLng(widget.latitude, widget.longitude);
      // move camera to new location
      _mapController.move(point, 15);
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final LatLng point = LatLng(widget.latitude, widget.longitude);

    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter: point,
        initialZoom: 15,
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.example.geolocation',
        ),
        MarkerLayer(
          markers: [
            Marker(
              point: point,
              width: 44,
              height: 44,
              child: const Icon(
                Icons.location_on_rounded,
                color: Color(0xFF2E66DA),
                size: 36,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _DetailBox extends StatelessWidget {
  const _DetailBox({
    required this.label,
    required this.line1,
    required this.line2,
    required this.blueText,
  });

  final String label;
  final String line1;
  final String line2;
  final bool blueText;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color boxColor =
        isDark ? const Color(0xFF283244) : const Color(0xFFD9DCE1);
    final Color labelColor =
        isDark ? const Color(0xFFA4B0C6) : const Color(0xFF8F95A0);
    final Color valueColor = blueText
        ? (isDark ? const Color(0xFF8FB3FF) : const Color(0xFF3C6FD8))
        : (isDark ? const Color(0xFFD7DEEC) : const Color(0xFF4D545E));

    return Container(
      padding: const EdgeInsets.fromLTRB(9, 10, 9, 9),
      decoration: BoxDecoration(
        color: boxColor,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              color: labelColor,
              fontWeight: FontWeight.w700,
              fontSize: 9,
              letterSpacing: 0.7,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            line1,
            style: TextStyle(
              color: valueColor,
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            line2,
            style: TextStyle(
              color: valueColor,
              fontWeight: FontWeight.w700,
              fontSize: 15,
              height: 1.05,
            ),
          ),
        ],
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({
    this.activeHome = false,
    this.activeGallery = false,
    this.activeSettings = false,
    this.onHomeTap,
    this.onGalleryTap,
    this.onSettingsTap,
  });

  final bool activeHome;
  final bool activeGallery;
  final bool activeSettings;
  final VoidCallback? onHomeTap;
  final VoidCallback? onGalleryTap;
  final VoidCallback? onSettingsTap;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color shellColor =
        isDark ? const Color(0xFF1A212E) : const Color(0xFFECEEF3);
    final Color captureColor =
        activeHome ? const Color(0xFF3F6DE4) : const Color(0xFF5F83E9);

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
      child: SizedBox(
        height: 86,
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                height: 66,
                decoration: BoxDecoration(
                  color: shellColor,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: isDark
                          ? const Color(0x2D000000)
                          : const Color(0x14000000),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _NavItem(
                        icon: Icons.photo_library_rounded,
                        label: 'GALLERY',
                        active: activeGallery,
                        onTap: onGalleryTap,
                      ),
                    ),
                    const SizedBox(width: 92),
                    Expanded(
                      child: _NavItem(
                        icon: Icons.settings,
                        label: 'SETTINGS',
                        active: activeSettings,
                        onTap: onSettingsTap,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              top: 0,
              child: GestureDetector(
                onTap: onHomeTap,
                child: Container(
                  width: 70,
                  height: 70,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        captureColor,
                        isDark ? const Color(0xFF4D73DE) : const Color(0xFF6D48A7),
                      ],
                    ),
                    border: Border.all(
                      color: isDark ? const Color(0xFF2A3140) : const Color(0xFFF5F6FA),
                      width: 3,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF7C55C9).withValues(alpha: 0.33),
                        blurRadius: 14,
                        offset: const Offset(0, 7),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.camera_alt_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                      const SizedBox(height: 1),
                      Text(
                        'HOME',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.95),
                          fontSize: 10,
                          letterSpacing: 0.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

const String _demoYoutubeVideoId = 'RYwE1exebz4';

bool get _supportsEmbeddedYoutube {
  if (kIsWeb) {
    return true;
  }
  return Platform.isAndroid || Platform.isIOS || Platform.isMacOS;
}

class _AdVideoPreview extends StatefulWidget {
  const _AdVideoPreview({
    required this.aspectRatio,
    this.borderRadius = 12,
    this.label,
    this.compact = false,
  });

  final double aspectRatio;
  final double borderRadius;
  final String? label;
  final bool compact;

  @override
  State<_AdVideoPreview> createState() => _AdVideoPreviewState();
}

class _AdVideoPreviewState extends State<_AdVideoPreview> {
  YoutubePlayerController? _controller;
  bool _embedAvailable = false;

  @override
  void initState() {
    super.initState();
    if (!_supportsEmbeddedYoutube) {
      return;
    }
    try {
      _controller = YoutubePlayerController.fromVideoId(
        videoId: _demoYoutubeVideoId,
        autoPlay: true,
        params: const YoutubePlayerParams(
          pointerEvents: PointerEvents.none,
          showControls: false,
          showFullscreenButton: false,
          loop: true,
          strictRelatedVideos: true,
          enableCaption: false,
        ),
      )..mute();
      _embedAvailable = true;
    } catch (_) {
      _embedAvailable = false;
    }
  }

  @override
  void dispose() {
    _controller?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),
      child: AspectRatio(
        aspectRatio: widget.aspectRatio,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (_embedAvailable && _controller != null)
              Positioned.fill(
                child: IgnorePointer(
                  child: YoutubePlayer(
                    controller: _controller!,
                    aspectRatio: widget.aspectRatio,
                  ),
                ),
              )
            else
              Container(
                color: const Color(0xFF22314C),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.play_circle_fill_rounded,
                  color: Colors.white70,
                  size: 28,
                ),
              ),
            Positioned.fill(
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      Color(0x85000000),
                      Color(0x25000000),
                      Color(0x00000000),
                    ],
                  ),
                ),
              ),
            ),
            if (widget.label != null)
              Positioned(
                left: 10,
                bottom: 8,
                child: Text(
                  widget.label!,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: widget.compact ? 9 : 11,
                    letterSpacing: 0.35,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AdVideoFill extends StatefulWidget {
  const _AdVideoFill({
    this.borderRadius = 14,
  });

  final double borderRadius;

  @override
  State<_AdVideoFill> createState() => _AdVideoFillState();
}

class _AdVideoFillState extends State<_AdVideoFill> {
  YoutubePlayerController? _controller;
  bool _embedAvailable = false;

  @override
  void initState() {
    super.initState();
    if (!_supportsEmbeddedYoutube) {
      return;
    }
    try {
      _controller = YoutubePlayerController.fromVideoId(
        videoId: _demoYoutubeVideoId,
        autoPlay: true,
        params: const YoutubePlayerParams(
          pointerEvents: PointerEvents.none,
          showControls: false,
          showFullscreenButton: false,
          loop: true,
          strictRelatedVideos: true,
          enableCaption: false,
        ),
      )..mute();
      _embedAvailable = true;
    } catch (_) {
      _embedAvailable = false;
    }
  }

  @override
  void dispose() {
    _controller?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(widget.borderRadius),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double width = constraints.maxWidth;
          final double videoHeight = width * 9 / 16;

          return Stack(
            fit: StackFit.expand,
            children: [
              if (_embedAvailable && _controller != null)
                Center(
                  child: SizedBox(
                    width: width,
                    height: videoHeight,
                    child: IgnorePointer(
                      child: YoutubePlayer(
                        controller: _controller!,
                        aspectRatio: 16 / 9,
                      ),
                    ),
                  ),
                )
              else
                Container(
                  color: const Color(0xFF1E2E4D),
                  alignment: Alignment.center,
                  child: const Icon(
                    Icons.play_circle_fill_rounded,
                    color: Colors.white70,
                    size: 30,
                  ),
                ),
              Positioned.fill(
                child: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x33000000),
                        Color(0x67000000),
                        Color(0x88000000),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _StartupAdDialog extends StatefulWidget {
  const _StartupAdDialog();

  @override
  State<_StartupAdDialog> createState() => _StartupAdDialogState();
}

class _StartupAdDialogState extends State<_StartupAdDialog> {
  static const int _cancelDelaySeconds = 15;
  static const int _autoCloseAfterCancelSeconds = 5;
  int _secondsLeft = _cancelDelaySeconds;
  Timer? _countdownTimer;
  Timer? _autoCloseTimer;

  @override
  void initState() {
    super.initState();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_secondsLeft <= 1) {
        timer.cancel();
        setState(() {
          _secondsLeft = 0;
        });
        _startAutoCloseTimer();
        return;
      }
      setState(() {
        _secondsLeft -= 1;
      });
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _autoCloseTimer?.cancel();
    super.dispose();
  }

  void _startAutoCloseTimer() {
    if (_autoCloseTimer != null) {
      return;
    }
    _autoCloseTimer = Timer(
      const Duration(seconds: _autoCloseAfterCancelSeconds),
      _closeAdDialog,
    );
  }

  void _closeAdDialog() {
    if (!mounted) {
      return;
    }
    _countdownTimer?.cancel();
    _autoCloseTimer?.cancel();
    final NavigatorState navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
      return;
    }
    Navigator.of(context, rootNavigator: true).maybePop();
  }

  void _tryCloseAd() {
    if (_secondsLeft > 0) {
      return;
    }
    _closeAdDialog();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color cardColor = isDark ? const Color(0xFF111826) : Colors.white;
    final double maxDialogHeight = MediaQuery.sizeOf(context).height * 0.72;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 390,
          maxHeight: maxDialogHeight,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: cardColor,
            borderRadius: BorderRadius.circular(22),
            boxShadow: const [
              BoxShadow(
                color: Color(0x36000000),
                blurRadius: 24,
                offset: Offset(0, 12),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
            child: Stack(
              children: [
                const _AdVideoPreview(
                  aspectRatio: 16 / 9,
                  borderRadius: 16,
                  label: '',
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: Material(
                    color: Colors.transparent,
                    child: SizedBox(
                      width: 40,
                      height: 40,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: _tryCloseAd,
                        child: Center(
                          child: Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: _secondsLeft == 0
                                  ? const Color(0x830B1220)
                                  : const Color(0x5B0B1220),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0x35FFFFFF),
                                width: 0.7,
                              ),
                            ),
                            child: Center(
                              child: _secondsLeft == 0
                                  ? const Icon(
                                      Icons.close_rounded,
                                      color: Colors.white,
                                      size: 16,
                                    )
                                  : Text(
                                      '$_secondsLeft',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniAdBanner extends StatefulWidget {
  const _MiniAdBanner({
    required this.title,
    required this.subtitle,
    required this.ctaLabel,
  });

  final String title;
  final String subtitle;
  final String ctaLabel;

  @override
  State<_MiniAdBanner> createState() => _MiniAdBannerState();
}

class _MiniAdBannerState extends State<_MiniAdBanner> {
  bool _isVisible = true;

  void _dismissBanner() {
    if (!_isVisible || !mounted) {
      return;
    }
    setState(() {
      _isVisible = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_isVisible) {
      return const SizedBox.shrink();
    }

    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color closeBg = isDark ? const Color(0xCC20304F) : const Color(0xCC1B2740);

    return Container(
      height: 76,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF243958) : const Color(0xFF355FC9),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: isDark ? const Color(0x30000000) : const Color(0x1A2E5ED6),
            blurRadius: 14,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Stack(
        children: [
          const Positioned.fill(
            child: IgnorePointer(
              ignoring: true,
              child: _AdVideoFill(borderRadius: 14),
            ),
          ),
          Positioned(
            top: 2,
            right: 2,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _dismissBanner,
              onTapDown: (_) => _dismissBanner(),
              child: SizedBox(
                width: 40,
                height: 40,
                child: Center(
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: closeBg,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: const Color(0x55FFFFFF),
                        width: 0.7,
                      ),
                    ),
                    child: const Icon(
                      Icons.close_rounded,
                      color: Colors.white,
                      size: 14,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.active,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color iconColor =
        active
            ? const Color(0xFF3F6DE4)
            : (isDark ? const Color(0xFF8B97AB) : const Color(0xFF9DA6B5));
    final Color textColor =
        active
            ? const Color(0xFF3F6DE4)
            : (isDark ? const Color(0xFF8B97AB) : const Color(0xFF95A0B1));

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 20, color: iconColor),
            const SizedBox(height: 3),
            Text(
              label,
              style: TextStyle(
                color: textColor,
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.55,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

