// Created by Jobs on 2026年11月10日，星期二.
// 用当前 SDK 已缓存的标准 YAML / pub_semver 解释工程约束，不改 pubspec。
import 'dart:convert';
import 'dart:io';

import 'package:pub_semver/pub_semver.dart';
import 'package:yaml/yaml.dart';

// 只遍历运行依赖。平台包经父包分派时可跳过，工程直接引用移动端实现仍须检查。
void verifyHarmonyPlugins(String project, String sdk) {
  final configFile = File('$project/.dart_tool/package_config.json');
  final config = jsonDecode(configFile.readAsStringSync());
  if (config is! Map || config['configVersion'] != 2 || config['packages'] is! List) {
    throw FormatException('当前工程的 package_config.json 无效，请用选定 SDK 执行 pub get。');
  }
  final packages = <String, Uri>{};
  for (final entry in config['packages'] as List) {
    if (entry is! Map || entry['name'] is! String || entry['rootUri'] is! String) {
      throw FormatException('依赖索引存在无效条目。');
    }
    final name = entry['name'] as String;
    final uri = configFile.uri.resolve(entry['rootUri'] as String);
    if (uri.scheme != 'file' || packages.containsKey(name)) throw FormatException('依赖索引条目无效：$name');
    packages[name] = uri;
  }
  if (packages['flutter'] == null || !FileSystemEntity.identicalSync(
      Directory.fromUri(packages['flutter']!).path, '$sdk/packages/flutter')) {
    throw StateError('依赖索引未指向所选鸿蒙 Flutter SDK，请使用该 SDK 执行 pub get。');
  }

  final specs = <String, Map>{};
  Map spec(String name) {
    return specs.putIfAbsent(name, () {
      final location = packages[name];
      if (location == null) throw StateError('运行依赖未解析：$name');
      final file = File('${Directory.fromUri(location).path}/pubspec.yaml');
      final yaml = loadYaml(file.readAsStringSync());
      if (yaml is! Map || yaml['name'] != name) throw FormatException('包清单名称无效：$name');
      return yaml;
    });
  }
  Map plugin(Map document) {
    final flutter = document['flutter'];
    final declaration = flutter is Map ? flutter['plugin'] : null;
    return declaration is Map ? declaration : {};
  }
  Iterable<String> dependencies(Map document) {
    final value = document['dependencies'];
    if (value == null) return const [];
    if (value is! Map || value.keys.any((name) => name is! String)) throw FormatException('无效的运行依赖声明。');
    return value.keys.cast<String>();
  }
  final visited = <String>{};
  final unsupported = <String>[];
  void visit(String name, String? parent) {
    if (name == 'flutter' || visited.contains(name)) return;
    final document = spec(name);
    final declaration = plugin(document);
    final rawPlatforms = declaration['platforms'];
    final platforms = rawPlatforms is Map ? rawPlatforms : const {};
    if (parent != null && declaration['implements'] == parent && !platforms.containsKey('ohos')) return;
    visited.add(name);
    if ((platforms.containsKey('android') || platforms.containsKey('ios')) && !platforms.containsKey('ohos')) {
      unsupported.add(name);
      return;
    }
    final ohos = platforms['ohos'];
    if (ohos is Map && ohos.containsKey('default_package')) {
      final selected = ohos['default_package'];
      if (selected is! String || selected.isEmpty) throw FormatException('$name 的 ohos.default_package 无效。');
      final target = plugin(spec(selected))['platforms'];
      if (target is! Map || !target.containsKey('ohos')) throw StateError('鸿蒙联邦实现未声明 ohos 平台：$selected');
      visit(selected, name);
    }
    for (final child in dependencies(document)) {
      visit(child, name);
    }
  }
  final root = loadYaml(File('$project/pubspec.yaml').readAsStringSync());
  if (root is! Map) throw FormatException('工程 pubspec.yaml 无效。');
  for (final name in dependencies(root)) {
    visit(name, null);
  }
  if (unsupported.isNotEmpty) throw StateError('以下运行依赖的移动端原生插件未声明 ohos 支持：\n  - ${unsupported.join('\n  - ')}');
}

void main(List<String> args) {
  if (args.length == 3 && args[1] == 'plugins') {
    try {
      verifyHarmonyPlugins(args[0], args[2]);
      stdout.writeln('运行依赖及鸿蒙联邦插件声明已通过。');
    } catch (error) {
      stderr.writeln(error);
      exitCode = 1;
    }
    return;
  }
  try {
    if (args.length != 4) throw ArgumentError('Expected project, mode, Flutter and Dart version.');
    final document = loadYaml(File('${args[0]}/pubspec.yaml').readAsStringSync());
    if (document is! YamlMap || document['name'] is! String) throw StateError('Invalid project metadata.');
    final environment = document['environment'];
    if (environment != null && environment is! YamlMap) {
      throw const FormatException('Invalid environment mapping.');
    }
    VersionConstraint constraint(String key) {
      final value = environment is YamlMap ? environment[key] : null;
      if (value == null) return VersionConstraint.any;
      if (value is! String) throw StateError('Invalid SDK constraint.');
      return VersionConstraint.parse(value);
    }

    Version version(String value) => Version.parse(value.trim().split(' ').first.replaceFirst(RegExp(r'^v'), ''));
    final flutterConstraint = constraint('flutter');
    final dartConstraint = constraint('sdk');
    final flutterOk = flutterConstraint.allows(version(args[2]));
    final dartOk = args[1] == 'flutter' || dartConstraint.allows(version(args[3]));
    final dartLabel = args[1] == 'flutter' ? '未探测（Flutter 已不符合约束）' : args[3];
    if (args[1] != 'flutter' && args[1] != 'sdk') throw ArgumentError('Invalid mode.');
    stdout.writeln(jsonEncode({
      'schemaVersion': 1,
      'compatible': flutterOk && dartOk,
      'projectName': document['name'],
      'reason': flutterOk && dartOk
          ? ''
          : '候选 Flutter ${args[2]}、Dart $dartLabel；工程 environment.flutter 要求 $flutterConstraint，environment.sdk 要求 $dartConstraint',
    }));
    exit(flutterOk && dartOk ? 0 : 1);
  } catch (_) {
    stderr.writeln('无法完整解析工程 SDK 约束或候选版本；未修改工程。');
    exit(2);
  }
}
