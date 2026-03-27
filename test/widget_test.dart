import 'package:flutter_test/flutter_test.dart';

import 'package:geolocation/main.dart';

void main() {
  testWidgets('GeoCapture screen renders', (WidgetTester tester) async {
    await tester.pumpWidget(const GeoCaptureApp());
    await tester.pump(const Duration(seconds: 3));

    expect(find.text('Geo Capture'), findsOneWidget);
    expect(find.text('CURRENT LOCATION'), findsOneWidget);
    expect(find.text('CAPTURE'), findsOneWidget);
  });
}
