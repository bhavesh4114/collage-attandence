part of geo_capture_app;

class GalleryPreviewScreen extends StatefulWidget {
  const GalleryPreviewScreen({
    super.key,
    this.capturedImagePath,
    this.locationTitle,
    this.coordinatesLine1,
    this.coordinatesLine2,
    this.timestampLine1,
    this.timestampLine2,
    this.latitude,
    this.longitude,
  });

  final String? capturedImagePath;
  final String? locationTitle;
  final String? coordinatesLine1;
  final String? coordinatesLine2;
  final String? timestampLine1;
  final String? timestampLine2;
  final double? latitude;
  final double? longitude;

  @override
  State<GalleryPreviewScreen> createState() => _GalleryPreviewScreenState();
}

class _GalleryPreviewScreenState extends State<GalleryPreviewScreen> {
  static const String _imagePathKey = 'capture_image_path';
  static const String _latitudeKey = 'capture_latitude';
  static const String _longitudeKey = 'capture_longitude';
  static const String _altitudeKey = 'capture_altitude';
  static const String _capturedAtKey = 'capture_captured_at';
  static const String _locationTitleKey = 'capture_location_title';

  final ImagePicker _imagePicker = ImagePicker();

  String? _capturedImagePath;
  String _locationTitle = 'Presidio, San Francisco, CA';
  String _coordinatesLine1 = '37.7989° N,';
  String _coordinatesLine2 = '122.4662° W';
  String _timestampLine1 = 'OCT 24, 2023 •';
  String _timestampLine2 = '08:42 AM';
  double? _latitude;
  double? _longitude;

  bool _isSavingToGallery = false;
  bool _isRetaking = false;
  DateTime _overlayDateTime = DateTime.now();

  @override
  void initState() {
    super.initState();
    _capturedImagePath = widget.capturedImagePath;
    _locationTitle = widget.locationTitle ?? _locationTitle;
    _coordinatesLine1 = widget.coordinatesLine1 ?? _coordinatesLine1;
    _coordinatesLine2 = widget.coordinatesLine2 ?? _coordinatesLine2;
    _timestampLine1 = widget.timestampLine1 ?? _timestampLine1;
    _timestampLine2 = widget.timestampLine2 ?? _timestampLine2;
    _latitude = widget.latitude;
    _longitude = widget.longitude;
    _loadInitialOverlayDateTime();
  }

  Future<void> _loadInitialOverlayDateTime() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_capturedAtKey);
    final DateTime? parsed = raw == null ? null : DateTime.tryParse(raw);
    if (!mounted || parsed == null) {
      return;
    }
    setState(() {
      _overlayDateTime = parsed;
    });
  }

  Future<void> _pickOverlayDate() async {
    final DateTime initial = _overlayDateTime;
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) {
      return;
    }
    final DateTime updated = DateTime(
      picked.year,
      picked.month,
      picked.day,
      initial.hour,
      initial.minute,
    );
    await _applyEditedOverlayDateTime(updated);
  }

  Future<void> _pickOverlayTime() async {
    final DateTime initial = _overlayDateTime;
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (picked == null) {
      return;
    }
    final DateTime updated = DateTime(
      initial.year,
      initial.month,
      initial.day,
      picked.hour,
      picked.minute,
    );
    await _applyEditedOverlayDateTime(updated);
  }

  Future<void> _applyEditedOverlayDateTime(DateTime value) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    if (!mounted) {
      return;
    }
    setState(() {
      _overlayDateTime = value;
      _timestampLine1 = _formatDate(value);
      _timestampLine2 = '${_formatTime(value)}\n${_utcOffsetLabel(value.timeZoneOffset)}';
    });
    await prefs.setString(_capturedAtKey, value.toIso8601String());
  }

  Future<void> _saveToGallery() async {
    final String? path = _capturedImagePath;
    if (path == null || !File(path).existsSync()) {
      _showSnack('No captured image to save');
      return;
    }

    setState(() {
      _isSavingToGallery = true;
    });

    String? overlayImagePath;
    try {
      try {
        overlayImagePath = await _buildOverlayImageForSave(path);
      } catch (_) {
        overlayImagePath = null;
      }

      final bool? success = await GallerySaver.saveImage(
        overlayImagePath ?? path,
        albumName: 'GeoCapture',
      );
      if (!mounted) {
        return;
      }
      _showSnack(
        success == true
            ? 'Image saved to mobile gallery'
            : 'Gallery save failed',
      );
    } catch (error) {
      if (!mounted) {
        return;
      }
      _showSnack('Gallery save failed: ${_friendlyError(error)}');
    } finally {
      if (overlayImagePath != null) {
        final File overlayFile = File(overlayImagePath);
        if (await overlayFile.exists()) {
          await overlayFile.delete();
        }
      }
      if (mounted) {
        setState(() {
          _isSavingToGallery = false;
        });
      }
    }
  }

  Future<String> _buildOverlayImageForSave(String sourcePath) async {
    final Uint8List bytes = await File(sourcePath).readAsBytes();
    final ui.Codec codec = await ui.instantiateImageCodec(bytes);
    final ui.FrameInfo frameInfo = await codec.getNextFrame();
    final ui.Image sourceImage = frameInfo.image;

    final double width = sourceImage.width.toDouble();
    final double height = sourceImage.height.toDouble();
    final Rect fullRect = Rect.fromLTWH(0, 0, width, height);

    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(recorder);
    canvas.drawImageRect(sourceImage, fullRect, fullRect, Paint());

    final double overlayHeight = height * 0.40;
    final double overlayTop = height - overlayHeight;
    final Rect overlayRect = Rect.fromLTWH(0, overlayTop, width, overlayHeight);
    canvas.drawRect(
      overlayRect,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, overlayTop),
          Offset(0, height),
          const <Color>[
            Color(0x0011151A),
            Color(0xC011151A),
            Color(0xEF10141D),
          ],
          const <double>[0, 0.33, 1],
        ),
    );

    final double outerPadding = width * 0.045;
    final double panelTop = overlayTop + (overlayHeight * 0.06);
    final double panelHeight = overlayHeight * 0.88;
    final RRect panel = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        outerPadding,
        panelTop,
        width - (outerPadding * 2),
        panelHeight,
      ),
      Radius.circular(width * 0.028),
    );
    canvas.drawRRect(panel, Paint()..color = const Color(0x3A0E1623));
    canvas.drawRRect(
      panel,
      Paint()
        ..color = const Color(0x4AFFFFFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (width * 0.0022).clamp(1.2, 2.0).toDouble(),
    );

    final double labelSize = (width * 0.034).clamp(13.0, 24.0).toDouble();
    final double titleSize = (width * 0.065).clamp(21.0, 44.0).toDouble();
    final double valueSize = (width * 0.046).clamp(16.0, 32.0).toDouble();
    final double metaLabelSize = (width * 0.030).clamp(12.0, 20.0).toDouble();

    final double contentStartX = outerPadding + (width * 0.048);
    final double contentWidth = width - (contentStartX * 2);
    double currentY = panelTop + (overlayHeight * 0.08);

    final double headingHeight = _paintOverlayText(
      canvas: canvas,
      text: 'CURRENT LOCATION',
      offset: Offset(contentStartX, currentY),
      maxWidth: contentWidth,
      fontSize: labelSize,
      fontWeight: FontWeight.w700,
      color: const Color(0xFFD6DEE8),
      letterSpacing: 1.3,
      maxLines: 1,
    );
    currentY += headingHeight + (overlayHeight * 0.018);

    final double titleHeight = _paintOverlayText(
      canvas: canvas,
      text: _locationTitle,
      offset: Offset(contentStartX, currentY),
      maxWidth: contentWidth,
      fontSize: titleSize,
      fontWeight: FontWeight.w700,
      color: Colors.white,
      letterSpacing: 0.1,
      maxLines: 2,
      height: 1.08,
    );
    currentY += titleHeight + (overlayHeight * 0.030);

    final double boxGap = width * 0.028;
    final double boxWidth = (contentWidth - boxGap) / 2;
    final double boxHeight = overlayHeight * 0.30;
    final double maxBoxTop = (panelTop + panelHeight) - boxHeight - (overlayHeight * 0.06);
    final double boxTop = currentY > maxBoxTop ? maxBoxTop : currentY;

    final RRect leftBox = RRect.fromRectAndRadius(
      Rect.fromLTWH(contentStartX, boxTop, boxWidth, boxHeight),
      Radius.circular(width * 0.026),
    );
    final RRect rightBox = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        contentStartX + boxWidth + boxGap,
        boxTop,
        boxWidth,
        boxHeight,
      ),
      Radius.circular(width * 0.026),
    );

    final Paint boxPaint = Paint()..color = const Color(0x2EFFFFFF);
    canvas.drawRRect(leftBox, boxPaint);
    canvas.drawRRect(rightBox, boxPaint);

    final double innerPadX = boxWidth * 0.09;
    final double innerPadY = boxHeight * 0.13;
    final double boxContentWidth = boxWidth - (innerPadX * 2);
    final double firstLineY = boxTop + innerPadY;

    _paintOverlayText(
      canvas: canvas,
      text: 'COORDINATES',
      offset: Offset(contentStartX + innerPadX, firstLineY),
      maxWidth: boxContentWidth,
      fontSize: metaLabelSize,
      fontWeight: FontWeight.w700,
      color: const Color(0xFFD7E2ED),
      letterSpacing: 1.15,
      maxLines: 1,
    );
    _paintOverlayText(
      canvas: canvas,
      text: '$_coordinatesLine1\n$_coordinatesLine2',
      offset: Offset(
        contentStartX + innerPadX,
        firstLineY + (metaLabelSize * 1.45),
      ),
      maxWidth: boxContentWidth,
      fontSize: valueSize,
      fontWeight: FontWeight.w600,
      color: Colors.white,
      letterSpacing: 0.2,
      maxLines: 2,
      height: 1.12,
    );

    final double rightX = contentStartX + boxWidth + boxGap + innerPadX;
    _paintOverlayText(
      canvas: canvas,
      text: 'TIMESTAMP',
      offset: Offset(rightX, firstLineY),
      maxWidth: boxContentWidth,
      fontSize: metaLabelSize,
      fontWeight: FontWeight.w700,
      color: const Color(0xFFD7E2ED),
      letterSpacing: 1.15,
      maxLines: 1,
    );
    _paintOverlayText(
      canvas: canvas,
      text: '$_timestampLine1\n$_timestampLine2',
      offset: Offset(rightX, firstLineY + (metaLabelSize * 1.45)),
      maxWidth: boxContentWidth,
      fontSize: valueSize,
      fontWeight: FontWeight.w600,
      color: Colors.white,
      letterSpacing: 0.2,
      maxLines: 3,
      height: 1.12,
    );

    final ui.Image outputImage = await recorder
        .endRecording()
        .toImage(sourceImage.width, sourceImage.height);
    final ByteData? pngData = await outputImage.toByteData(
      format: ui.ImageByteFormat.png,
    );
    if (pngData == null) {
      throw Exception('Failed to render overlay image');
    }

    final Directory tempDir = await getTemporaryDirectory();
    final String outputPath =
        '${tempDir.path}${Platform.pathSeparator}geocapture_overlay_${DateTime.now().millisecondsSinceEpoch}.png';
    final File outputFile = File(outputPath);
    await outputFile.writeAsBytes(
      pngData.buffer.asUint8List(),
      flush: true,
    );
    return outputFile.path;
  }

  double _paintOverlayText({
    required Canvas canvas,
    required String text,
    required Offset offset,
    required double maxWidth,
    required double fontSize,
    required FontWeight fontWeight,
    required Color color,
    required double letterSpacing,
    required int maxLines,
    double height = 1.22,
  }) {
    final TextPainter painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: fontSize,
          fontWeight: fontWeight,
          letterSpacing: letterSpacing,
          height: height,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: maxLines,
      ellipsis: '...',
    );
    painter.layout(maxWidth: maxWidth);
    painter.paint(canvas, offset);
    return painter.height;
  }

  Future<void> _retakePhoto() async {
    if (_isRetaking) {
      return;
    }

    setState(() {
      _isRetaking = true;
    });

    try {
      final XFile? photo = await _imagePicker.pickImage(
        source: ImageSource.camera,
        imageQuality: 95,
      );
      if (photo == null) {
        if (mounted) {
          _showSnack('Retake cancelled');
        }
        return;
      }

      final Position position = await _getAccuratePosition();
      final Placemark? place = await _reverseGeocode(
        position.latitude,
        position.longitude,
      );
      final DateTime capturedAt = DateTime.now();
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
        _locationTitle = locationTitle;
        _overlayDateTime = capturedAt;
        _coordinatesLine1 = _formatCoordinate(position.latitude, true);
        _coordinatesLine2 = _formatCoordinate(position.longitude, false);
        _timestampLine1 = _formatDate(capturedAt);
        _timestampLine2 =
            '${_formatTime(capturedAt)}\n${_utcOffsetLabel(capturedAt.timeZoneOffset)}';
      });

      _showSnack('New photo captured');
    } catch (error) {
      if (!mounted) {
        return;
      }
      _showSnack(_friendlyError(error));
    } finally {
      if (mounted) {
        setState(() {
          _isRetaking = false;
        });
      }
    }
  }

  Future<Position> _getAccuratePosition() async {
    final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw Exception('Enable GPS first');
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw Exception('Location permission required');
    }

    return Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );
  }

  Future<Placemark?> _reverseGeocode(double latitude, double longitude) async {
    try {
      final List<Placemark> places = await placemarkFromCoordinates(
        latitude,
        longitude,
      );
      return places.isEmpty ? null : places.first;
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
    return File(sourcePath).copy(targetPath).then((File f) => f.path);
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

  String _friendlyError(Object error) {
    final String message = error.toString().replaceFirst('Exception: ', '');
    return message.trim().isEmpty ? 'Operation failed' : message;
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _showEditLocationDialog() async {
    final TextEditingController titleController =
        TextEditingController(text: _locationTitle);
    final TextEditingController latController = TextEditingController(
        text: _latitude == null ? '' : _latitude!.toStringAsFixed(6));
    final TextEditingController lonController = TextEditingController(
        text: _longitude == null ? '' : _longitude!.toStringAsFixed(6));

    final bool? saved = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Edit Location'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleController,
                  decoration: const InputDecoration(labelText: 'Location title'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: latController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Latitude'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: lonController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Longitude'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                final String title = titleController.text.trim();
                final String latText = latController.text.trim();
                final String lonText = lonController.text.trim();
                double? lat = double.tryParse(latText);
                double? lon = double.tryParse(lonText);

                // If coordinates not provided or invalid, try geocoding the title/address
                if (lat == null || lon == null) {
                  try {
                    final List<Location> locs =
                        await locationFromAddress(title);
                    if (locs.isNotEmpty) {
                      lat = locs.first.latitude;
                      lon = locs.first.longitude;
                    }
                  } catch (_) {
                    // ignore, will handle below
                  }
                }

                if (lat == null || lon == null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text(
                            'Enter valid coordinates or a resolvable address')),
                  );
                  return;
                }

                final SharedPreferences prefs =
                    await SharedPreferences.getInstance();
                await prefs.setString(_locationTitleKey, title);
                await prefs.setDouble(_latitudeKey, lat);
                await prefs.setDouble(_longitudeKey, lon);

                if (!mounted) return;
                setState(() {
                  _locationTitle = title;
                  _latitude = lat;
                  _longitude = lon;
                  _coordinatesLine1 = _formatCoordinate(lat!, true);
                  _coordinatesLine2 = _formatCoordinate(lon!, false);
                });

                Navigator.of(context).pop(true);
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    if (saved == true) {
      _showSnack('Location updated');
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color headerColor =
        isDark ? const Color(0xFFE1E8F6) : const Color(0xFF131B33);
    final Color accent = isDark ? const Color(0xFF8DACFF) : const Color(0xFF2656D9);
    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F141D) : const Color(0xFFF0F2F6),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
                  child: Row(
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(30),
                        onTap: () => Navigator.of(context).pop(),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            Icons.arrow_back_rounded,
                            color: accent,
                            size: 34,
                          ),
                        ),
                      ),
                      const SizedBox(width: 20),
                      Text(
                        'Preview',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: headerColor,
                        ),
                      ),
                      const Spacer(),
                      InkWell(
                        borderRadius: BorderRadius.circular(24),
                        onTap: AppThemeController.toggleTheme,
                        child: Padding(
                          padding: EdgeInsets.all(3),
                          child: Icon(
                            isDark
                                ? Icons.light_mode_rounded
                                : Icons.dark_mode_rounded,
                            color: accent,
                            size: 24,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 22),
                    child: Column(
                      children: [
                        _PreviewPhotoCard(
                          capturedImagePath: _capturedImagePath,
                          locationTitle: _locationTitle,
                          coordinatesLine1: _coordinatesLine1,
                          coordinatesLine2: _coordinatesLine2,
                          timestampLine1: _timestampLine1,
                          timestampLine2: _timestampLine2,
                        ),
                        const SizedBox(height: 12),
                        _DateTimeEditorCard(
                          dateText: _timestampLine1,
                          timeText: _timestampLine2.split('\n').first.trim(),
                          onEditDate: _pickOverlayDate,
                          onEditTime: _pickOverlayTime,
                        ),
                        const SizedBox(height: 20),
                        _PrimaryActionButton(
                          onTap: _saveToGallery,
                          isLoading: _isSavingToGallery,
                        ),
                        const SizedBox(height: 12),
                        _RetakeButton(
                          onTap: _retakePhoto,
                          isLoading: _isRetaking,
                        ),
                        if (_capturedImagePath != null &&
                            _latitude != null &&
                            _longitude != null) ...[
                          const SizedBox(height: 14),
                          _SavedImageLocationPanel(
                            locationTitle: _locationTitle,
                            coordinatesLine1: _coordinatesLine1,
                            coordinatesLine2: _coordinatesLine2,
                            timestampLine1: _timestampLine1,
                            timestampLine2: _timestampLine2,
                            latitude: _latitude!,
                            longitude: _longitude!,
                            onEdit: _showEditLocationDialog,
                          ),
                        ],
                        const SizedBox(height: 20),
                        const Row(
                          children: [
                            Expanded(
                              child: _MetricCard(
                                icon: Icons.import_export_rounded,
                                label: 'ALTITUDE',
                                value: '142m',
                                suffix: 'ASL',
                              ),
                            ),
                            SizedBox(width: 16),
                            Expanded(
                              child: _MetricCard(
                                icon: Icons.explore_rounded,
                                label: 'BEARING',
                                value: '312°',
                                suffix: 'NW',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                      ],
                    ),
                  ),
                ),
                // const Padding(
                //   padding: EdgeInsets.fromLTRB(20, 0, 20, 10),
                //   child: _MiniAdBanner(
                //     title: 'New Ad Campaign',
                //     subtitle: 'Run location-based promotions from settings',
                //     ctaLabel: 'Explore',
                //   ),
                // ),
                _BottomBar(
                  activeGallery: true,
                  onHomeTap: () {
                    Navigator.of(context).popUntil((route) => route.isFirst);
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
    );
  }
}

class _DateTimeEditorCard extends StatelessWidget {
  const _DateTimeEditorCard({
    required this.dateText,
    required this.timeText,
    required this.onEditDate,
    required this.onEditTime,
  });

  final String dateText;
  final String timeText;
  final VoidCallback onEditDate;
  final VoidCallback onEditTime;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color labelColor =
        isDark ? const Color(0xFF9AA8C1) : const Color(0xFF6E7A8E);
    final Color valueColor =
        isDark ? const Color(0xFFE4EBFA) : const Color(0xFF1A2233);
    final Color cardColor =
        isDark ? const Color(0xFF1A212E) : const Color(0xFFF2F4F8);
    final Color borderColor =
        isDark ? const Color(0xFF2B3446) : const Color(0xFFE0E5EE);
    final Color actionColor =
        isDark ? const Color(0xFF8DACFF) : const Color(0xFF2C5ED8);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          Expanded(
            child: _DateTimeEditTile(
              icon: Icons.calendar_month_rounded,
              label: 'DATE',
              value: dateText,
              labelColor: labelColor,
              valueColor: valueColor,
              actionColor: actionColor,
              onTap: onEditDate,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _DateTimeEditTile(
              icon: Icons.access_time_rounded,
              label: 'TIME',
              value: timeText,
              labelColor: labelColor,
              valueColor: valueColor,
              actionColor: actionColor,
              onTap: onEditTime,
            ),
          ),
        ],
      ),
    );
  }
}

class _DateTimeEditTile extends StatelessWidget {
  const _DateTimeEditTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.labelColor,
    required this.valueColor,
    required this.actionColor,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color labelColor;
  final Color valueColor;
  final Color actionColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Row(
          children: [
            Icon(icon, size: 18, color: actionColor),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: labelColor,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: valueColor,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PreviewPhotoCard extends StatelessWidget {
  const _PreviewPhotoCard({
    required this.capturedImagePath,
    required this.locationTitle,
    required this.coordinatesLine1,
    required this.coordinatesLine2,
    required this.timestampLine1,
    required this.timestampLine2,
  });

  final String? capturedImagePath;
  final String locationTitle;
  final String coordinatesLine1;
  final String coordinatesLine2;
  final String timestampLine1;
  final String timestampLine2;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      height: 520,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              border: Border.all(
                color: isDark ? const Color(0xFF343E50) : const Color(0xFFDEE1E7),
                width: 2,
              ),
              color: isDark ? const Color(0xFF1A212E) : const Color(0xFFFAFAFC),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x15000000),
                  blurRadius: 20,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(26),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0xFFF9FAFD),
                            Color(0xFFF5F6FA),
                            Color(0xFFDFE3EA),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (capturedImagePath != null &&
                      File(capturedImagePath!).existsSync())
                    Positioned.fill(
                      child: Image.file(
                        File(capturedImagePath!),
                        fit: BoxFit.cover,
                      ),
                    ),
                  if (capturedImagePath == null ||
                      !File(capturedImagePath!).existsSync())
                    const Positioned.fill(child: _PreviewDefaultImage()),
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 188,
                    child: Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0x00000000),
                            Color(0x8E11151A),
                            Color(0xE011151A),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 34,
                    right: 34,
                    bottom: 114,
                    child: Text(
                      locationTitle,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                  Positioned(
                    left: 34,
                    right: 34,
                    bottom: 26,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _PreviewMetaBlock(
                            heading: 'COORDINATES',
                            line1: coordinatesLine1,
                            line2: coordinatesLine2,
                          ),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          child: _PreviewMetaBlock(
                            heading: 'TIMESTAMP',
                            line1: timestampLine1,
                            line2: timestampLine2,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            right: 18,
            top: -10,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF2B3447) : const Color(0xFFDDE1F5),
                borderRadius: BorderRadius.circular(999),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x14000000),
                    blurRadius: 12,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'HD SIGNAL',
                    style: TextStyle(
                      color: isDark
                          ? const Color(0xFFD3DBEA)
                          : const Color(0xFF4A516A),
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewDefaultImage extends StatelessWidget {
  const _PreviewDefaultImage();

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Image.network(
      'https://images.unsplash.com/photo-1544717305-2782549b5136?auto=format&fit=crop&w=900&q=80',
      fit: BoxFit.cover,
      errorBuilder: (BuildContext context, Object error, StackTrace? stackTrace) {
        return Container(
          color: isDark ? const Color(0xFF253044) : const Color(0xFFDCE1EA),
          alignment: Alignment.center,
          child: Text(
            'Preview Image',
            style: TextStyle(
              color: isDark ? const Color(0xFFC8D2E7) : const Color(0xFF4B5566),
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
        );
      },
      loadingBuilder: (
        BuildContext context,
        Widget child,
        ImageChunkEvent? loadingProgress,
      ) {
        if (loadingProgress == null) {
          return child;
        }
        return Container(
          color: isDark ? const Color(0xFF253044) : const Color(0xFFDCE1EA),
          alignment: Alignment.center,
          child: CircularProgressIndicator(
            color: isDark ? const Color(0xFF8FB3FF) : const Color(0xFF5B6C8F),
            strokeWidth: 2.2,
          ),
        );
      },
    );
  }
}

class _PreviewMetaBlock extends StatelessWidget {
  const _PreviewMetaBlock({
    required this.heading,
    required this.line1,
    required this.line2,
  });

  final String heading;
  final String line1;
  final String line2;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          heading,
          style: const TextStyle(
            fontSize: 10,
            color: Color(0xFFB7C2CF),
            fontWeight: FontWeight.w700,
            letterSpacing: 1.3,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          line1,
          style: const TextStyle(
            fontSize: 10,
            color: Color(0xFFE7EDF6),
            fontWeight: FontWeight.w500,
            letterSpacing: 0.8,
            height: 1.2,
          ),
        ),
        Text(
          line2,
          style: const TextStyle(
            fontSize: 10,
            color: Color(0xFFE7EDF6),
            fontWeight: FontWeight.w500,
            letterSpacing: 0.8,
            height: 1.2,
          ),
        ),
      ],
    );
  }
}

class _SavedImageLocationPanel extends StatelessWidget {
  const _SavedImageLocationPanel({
    required this.locationTitle,
    required this.coordinatesLine1,
    required this.coordinatesLine2,
    required this.timestampLine1,
    required this.timestampLine2,
    required this.latitude,
    required this.longitude,
    this.onEdit,
  });

  final String locationTitle;
  final String coordinatesLine1;
  final String coordinatesLine2;
  final String timestampLine1;
  final String timestampLine2;
  final double latitude;
  final double longitude;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1A212E) : const Color(0xFFE7EAF0),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'SAVED IMAGE LOCATION',
                  style: TextStyle(
                    color:
                        isDark ? const Color(0xFFA3AFC4) : const Color(0xFF7D8492),
                    fontWeight: FontWeight.w700,
                    fontSize: 10,
                    letterSpacing: 1,
                  ),
                ),
              ),
              if (onEdit != null)
                IconButton(
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: onEdit,
                  icon: Icon(
                    Icons.edit_rounded,
                    size: 18,
                    color: isDark ? const Color(0xFF9FB4DB) : const Color(0xFF51607A),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            locationTitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: isDark ? const Color(0xFFE1E8F6) : const Color(0xFF2E323A),
              fontWeight: FontWeight.w700,
              fontSize: 14,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 10),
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
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              height: 130,
              child: _ExactLocationMap(
                latitude: latitude,
                longitude: longitude,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PrimaryActionButton extends StatelessWidget {
  const _PrimaryActionButton({
    required this.onTap,
    this.isLoading = false,
  });

  final VoidCallback onTap;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: isLoading ? null : onTap,
      borderRadius: BorderRadius.circular(28),
      child: Container(
        width: double.infinity,
        height: 62,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          gradient: const LinearGradient(
            colors: [Color(0xFF2B5ED8), Color(0xFF4F77E7)],
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x333B66DA),
              blurRadius: 20,
              offset: Offset(0, 9),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isLoading)
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: Colors.white,
                ),
              )
            else
              const Icon(
                Icons.cloud_upload_rounded,
                color: Colors.white,
                size: 24,
              ),
            const SizedBox(width: 10),
            Text(
              isLoading ? 'Saving...' : 'Save to Gallery',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RetakeButton extends StatelessWidget {
  const _RetakeButton({
    required this.onTap,
    this.isLoading = false,
  });

  final VoidCallback onTap;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: isLoading ? null : onTap,
      borderRadius: BorderRadius.circular(28),
      child: Container(
        width: double.infinity,
        height: 62,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
            color: isDark ? const Color(0xFF3A4558) : const Color(0xFFD1D6DD),
            width: 4,
          ),
          color: isDark ? const Color(0xFF1D2533) : const Color(0xFFF3F4F7),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isLoading)
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2.1,
                  color: Color(0xFF222A32),
                ),
              )
            else
              Icon(
                Icons.replay_rounded,
                color: isDark ? Color(0xFFD6DEEC) : Color(0xFF222A32),
                size: 24,
              ),
            const SizedBox(width: 8),
            Text(
              isLoading ? 'Retaking...' : 'Retake Photo',
              style: TextStyle(
                color: isDark ? const Color(0xFFD6DEEC) : const Color(0xFF222A32),
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.suffix,
  });

  final IconData icon;
  final String label;
  final String value;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: 140,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1A212E) : const Color(0xFFE6E9EE),
        borderRadius: BorderRadius.circular(34),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isDark ? const Color(0xFF263248) : const Color(0xFFEFF2F7),
              border: Border.all(
                color: isDark ? const Color(0xFF38465F) : const Color(0xFFD7DBE3),
                width: 2,
              ),
            ),
            child: Icon(
              icon,
              color: isDark ? const Color(0xFF8FB3FF) : const Color(0xFF2F64DE),
              size: 16,
            ),
          ),
          const Spacer(),
          Text(
            label,
            style: TextStyle(
              color: isDark ? const Color(0xFFA8B4C9) : const Color(0xFF5C636C),
              fontWeight: FontWeight.w700,
              letterSpacing: 1.4,
              fontSize: 10,
            ),
          ),
          const SizedBox(height: 6),
          RichText(
            text: TextSpan(
              children: [
                TextSpan(
                  text: value,
                  style: TextStyle(
                    color: isDark
                        ? const Color(0xFFE1E8F6)
                        : const Color(0xFF1D252D),
                    fontWeight: FontWeight.w600,
                    fontSize: 18,
                  ),
                ),
                TextSpan(
                  text: ' $suffix',
                  style: TextStyle(
                    color: isDark
                        ? const Color(0xFFB2BDD1)
                        : const Color(0xFF4E5660),
                    fontWeight: FontWeight.w500,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

