import 'package:flutter/material.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
final ValueNotifier<int> homeTabNotifier = ValueNotifier<int>(0);
Map<String, String>? pendingFcmNavData;
