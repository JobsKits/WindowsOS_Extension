// RepairPackageImports.Tests.dart · JobsFlutterTools
// Created by Jobs on 2026年12月21日，星期一.
// 仅在独立的临时工程核对 Dart 导入计划、备份和拒绝写入的边界。
import 'dart:convert';
import 'dart:io';

import '../../【WindowsOS】Flutter开发相关辅助工具/Scripts/RepairPackageImports.dart/RepairPackageImports.dart'
    as repair;

int checks = 0;
void check(bool ok, String label) {
  if (!ok) throw StateError(label);
  checks++;
}

void rejects(void Function() operation, String label) {
  try {
    operation();
  } catch (_) {
    checks++;
    return;
  }
  throw StateError(label);
}

void main() {
  final dir = Directory.systemTemp.createTempSync('Jobs relative import ');
  try {
    final root = Directory('${dir.path}/Flutter 工程')..createSync();
    File write(String path, String value) {
      final file = File('${root.path}/$path')..createSync(recursive: true);
      file.writeAsStringSync(value);
      return file;
    }

    const yaml = 'name: my_app\ndependencies:\n  flutter: {sdk: flutter}\n';
    final manifest = write('pubspec.yaml', yaml);
    write('lib/测试.dart', '');
    write('lib/stub.dart', '');
    write('lib/a.g.dart', '');
    write('lib/nested/pubspec.yaml', yaml);
    write('lib/nested/source.dart', "import '../stub.dart';");
    write('lib/vendor/source.dart', "import '../stub.dart';");
    write('lib/fake.dart', "// Created by Other\nimport 'stub.dart';");
    write('lib/protected.dart', "/* DO NOT EDIT */\nimport 'stub.dart';");
    write('lib/mock.freezed.dart', "import 'stub.dart';");
    write('lib/empty.dart', "import 'not_found.dart';");
    write('lib/broken.dart', "import 'stub.dart'");
    write(
      'lib/sample.dart',
      '''/* outer /* import 'stub.dart'; */ still a comment */
import 'package:pkg/other.dart';
import 'a.g.dart';
import 'nested/source.dart';
import 'vendor/source.dart';
import '../../outside.dart';
export 'stub.dart';
part 'stub.dart';
const demo = "import 'stub.dart';";
''',
    );
    const input =
        "// Created by Jobs\r\nimport /* selector */ 'stub.dart' if (demo.key == 'stub.dart') '测试.dart' as tools show x;\r\n";
    final main = write('lib/main.dart', '\uFEFF$input');
    final original = main.readAsBytesSync();
    final other = write('test/main_test.dart', "import r'../lib/stub.dart';");
    final backup = Directory('${root.path}/.jobs_flutter_backups');
    final script = Platform.script
        .resolve(
          '../../【WindowsOS】Flutter开发相关辅助工具/Scripts/RepairPackageImports.dart/RepairPackageImports.dart',
        )
        .toFilePath();
    ProcessResult cli(List<String> args) => Process.runSync(
      Platform.resolvedExecutable,
      [script, 'repair-package-imports', root.path, ...args],
      workingDirectory: dir.path,
    );
    final preview = cli(['--dry-run']);
    check(
      preview.exitCode == 0 && preview.stdout.toString().contains('计划修改 2 个文件'),
      'preview ${preview.stderr}',
    );
    check(
      preview.stdout.toString().contains(
        'stub.dart → package:my_app/stub.dart',
      ),
      'preview must show the URI change',
    );
    check(!backup.existsSync(), 'preview created backups');
    check(
      cli([]).exitCode != 0 && !backup.existsSync(),
      'non-interactive confirmation',
    );
    final edits = repair.planImports(root.path);
    check(edits.length == 2, 'protected or excluded source included');
    check(
      edits.first.after ==
          input
              .replaceFirst("'stub.dart'", "'package:my_app/stub.dart'")
              .replaceFirst("'测试.dart'", "'package:my_app/测试.dart'"),
      'conditional or CRLF',
    );
    check(
      edits.last.after == "import r'package:my_app/stub.dart';",
      'outside lib relative import',
    );
    manifest.writeAsStringSync('name: duplicate\n$yaml');
    rejects(() => repair.planImports(root.path), 'duplicate name');
    manifest.writeAsStringSync('name: demo\ndescription: sdk: flutter\n');
    rejects(() => repair.planImports(root.path), 'fake Flutter');
    manifest.writeAsStringSync(yaml);
    if (!Platform.isWindows) {
      final external = Directory('${dir.path}/external')..createSync();
      File('${external.path}/a.dart')
          .writeAsStringSync("import '../stub.dart';");
      Link('${root.path}/lib/linked').createSync(external.path);
      write('lib/unsafe.dart', "import 'linked/a.dart';");
      check(repair.planImports(root.path).length == 2, 'followed symlink');
      final link = Link(backup.path)..createSync(external.path);
      rejects(() => repair.commitImports(root.path, edits), 'backup symlink');
      link.deleteSync();
    }
    other.writeAsStringSync('// user edit');
    rejects(
      () => repair.commitImports(root.path, edits),
      'changed file still written',
    );
    check(
      !backup.existsSync() && other.readAsStringSync() == '// user edit',
      'concurrent edit lost',
    );
    other.writeAsStringSync(edits.last.before);
    repair.commitImports(root.path, edits);
    check(
      main.readAsBytesSync().take(3).join(',') == '239,187,191',
      'lost BOM',
    );
    check(other.readAsStringSync() == edits.last.after, 'wrong test import');
    check(repair.planImports(root.path).isEmpty, 'non-idempotent repair');
    final folder = backup.listSync().single;
    final records = jsonDecode(
      File('${folder.path}/manifest.json').readAsStringSync(),
    );
    check(
      records.length == 2 &&
          File('${folder.path}/0.original').readAsBytesSync().join(',') ==
              original.join(','),
      'backup mismatch',
    );
    print('PASS: RepairPackageImports ($checks checks)');
  } finally {
    dir.deleteSync(recursive: true);
  }
}
