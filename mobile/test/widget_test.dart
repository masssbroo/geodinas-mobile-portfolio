import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:geodinas_mobile_app/main.dart';
import 'package:geodinas_mobile_app/screens/login_screen.dart';

void main() {
  testWidgets('Aplikasi menampilkan halaman login saat dibuka',
          (WidgetTester tester) async {
        // Jalankan widget utama aplikasi.
        await tester.pumpWidget(const GeoDinasApp());

        // Pastikan aplikasi dan halaman login tampil.
        expect(find.byType(GeoDinasApp), findsOneWidget);
        expect(find.byType(LoginScreen), findsOneWidget);

        // Lepaskan widget untuk membersihkan animasi dan controller.
        await tester.pumpWidget(const SizedBox.shrink());
      });
}
