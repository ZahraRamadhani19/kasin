import 'package:flutter/widgets.dart';
import 'package:google_sign_in_web/web_only.dart' as gsi;

/// Di web, Google mewajibkan tombol yang digambar oleh SDK Google sendiri.
Widget googleWebButton() => gsi.renderButton();
