import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

File _resolveSource(String relativePath) {
  final direct = File(relativePath);
  if (direct.existsSync()) {
    return direct;
  }
  final inPlugin = File('plugins/wifi_ssid/$relativePath');
  if (inPlugin.existsSync()) {
    return inPlugin;
  }
  return direct;
}

void main() {
  late String pluginSource;

  setUpAll(() {
    pluginSource = _resolveSource(
      'linux/wifi_ssid_plugin.cc',
    ).readAsStringSync();
  });

  test('Linux reads the SSID off the platform thread', () {
    final handlerStart = pluginSource.indexOf(
      'wifi_ssid_plugin_handle_method_call',
    );
    final handlerEnd = pluginSource.indexOf(
      'static void wifi_ssid_plugin_dispose',
      handlerStart,
    );
    expect(handlerStart, isNonNegative);
    expect(handlerEnd, greaterThan(handlerStart));

    final handler = pluginSource.substring(handlerStart, handlerEnd);
    expect(handler, contains('g_task_run_in_thread(task, get_ssid_task);'));
    expect(
      handler,
      isNot(contains('get_ssid_value')),
      reason: 'D-Bus reads can stall and must not run on the platform thread',
    );
    expect(handler, isNot(contains('g_dbus_proxy')));

    final taskStart = pluginSource.indexOf('static void get_ssid_task');
    final taskEnd = pluginSource.indexOf(
      'static void get_ssid_done',
      taskStart,
    );
    expect(taskStart, isNonNegative);
    expect(taskEnd, greaterThan(taskStart));
    expect(
      pluginSource.substring(taskStart, taskEnd),
      contains('get_ssid_value()'),
    );
  });

  test('Linux keeps NetworkManager, iwd and connman in order', () {
    final valueStart = pluginSource.indexOf('static gchar* get_ssid_value()');
    final valueEnd = pluginSource.indexOf(
      'static void get_ssid_task',
      valueStart,
    );
    expect(valueStart, isNonNegative);
    expect(valueEnd, greaterThan(valueStart));

    final value = pluginSource.substring(valueStart, valueEnd);
    final networkManager = value.indexOf('get_ssid_from_network_manager()');
    final iwd = value.indexOf('get_ssid_from_iwd()');
    final connman = value.indexOf('get_ssid_from_connman()');

    expect(networkManager, isNonNegative);
    expect(iwd, greaterThan(networkManager));
    expect(connman, greaterThan(iwd));
  });
}
