import 'dart:convert';
import 'dart:io';

import 'package:flutter_driver/flutter_driver.dart';

Future<void> main(List<String> arguments) async {
  final input = arguments.isEmpty
      ? 'build/integration_response_data.json'
      : arguments.first;
  final source = jsonDecode(await File(input).readAsString()) as Map;
  for (final entry in source.entries) {
    final timeline = Timeline.fromJson(
      Map<String, dynamic>.from(entry.value as Map),
    );
    final summary = TimelineSummary.summarize(timeline).summaryJson;
    final compact = <String, dynamic>{
      for (final key in const [
        'average_frame_build_time_millis',
        '90th_percentile_frame_build_time_millis',
        '99th_percentile_frame_build_time_millis',
        'worst_frame_build_time_millis',
        'missed_frame_build_budget_count',
        'average_frame_rasterizer_time_millis',
        '90th_percentile_frame_rasterizer_time_millis',
        '99th_percentile_frame_rasterizer_time_millis',
        'worst_frame_rasterizer_time_millis',
        'missed_frame_rasterizer_budget_count',
        'frame_count',
      ])
        if (summary.containsKey(key)) key: summary[key],
    };
    stdout.writeln('${entry.key}:');
    stdout.writeln(const JsonEncoder.withIndent('  ').convert(compact));
  }
}
