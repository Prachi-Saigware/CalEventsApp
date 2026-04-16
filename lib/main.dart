import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'controllers/calendar_controller.dart';
import 'views/calendar_view.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const CalEventsApp());
}

class CalEventsApp extends StatelessWidget {
  const CalEventsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: 'CalEvents',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
      ),
      initialBinding: BindingsBuilder(() {
        Get.put(CalendarController());
      }),
      home: const CalendarView(),
    );
  }
}
