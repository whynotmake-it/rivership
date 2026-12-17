@TestOn('vm')
@Timeout(Duration(minutes: 3))
library;

import 'dart:io';

import 'package:coil_cli/src/cli.dart';
import 'package:coil_cli/src/coil_source.dart';
import 'package:coil_cli/src/operations.dart';
import 'package:coil_cli/src/transform.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../src/temp_app.dart';

void main() {
  late String root;
  File file(String path) => File(p.join(root, path));

  setUp(() async {
    final app = await createTempApp();
    addTearDown(() => app.deleteSync(recursive: true));
    root = app.path;
  });

  test('force replaces only the files the app ejected', () async {
    final workspace = await EjectWorkspace.open(await resolveCoil(root), root);
    final main = file('lib/main.dart')
      ..createSync(recursive: true)
      ..writeAsStringSync('void main() {}');
    final helper = file('lib/ui/button/helper.dart')
      ..createSync(recursive: true)
      ..writeAsStringSync('// custom helper');
    for (final options in const [
      EjectOptions(library: 'main'),
      EjectOptions(into: 'lib/ui', force: true),
      EjectOptions(into: 'lib/../other'),
    ]) {
      await expectLater(
        eject(workspace, ['button'], options: options),
        throwsA(isA<EjectException>()),
      );
    }
    expect(main.readAsStringSync(), 'void main() {}');
    expect(helper.readAsStringSync(), '// custom helper');
    expect(file('.coil/ejected.yaml').existsSync(), isFalse);

    await eject(workspace, ['button']);
    final local = helper.copySync(file('lib/coil/button/helper.dart').path);
    final button = file('lib/coil/button/src/button.dart');
    final original = button.readAsStringSync();
    button.writeAsStringSync('// my edits');
    await eject(
      workspace,
      ['button'],
      options: const EjectOptions(force: true),
    );
    expect(button.readAsStringSync(), original);
    expect(local.readAsStringSync(), '// custom helper');
  });

  test('invalid or retroactive renames leave a usable app', () async {
    final workspace = await EjectWorkspace.open(await resolveCoil(root), root);
    for (final target in [
      'CoilButtonVariant',
      'CoilCard',
      'CoilTheme',
      'CoilFoldingRow',
      'class',
      '_Private',
    ]) {
      await expectLater(
        eject(
          workspace,
          ['button'],
          options: EjectOptions(renames: {'CoilButton': target}),
        ),
        throwsA(isA<EjectException>()),
      );
    }
    await eject(workspace, ['button']);
    await expectLater(
      eject(
        workspace,
        ['dialog'],
        options: const EjectOptions(renames: {'CoilButton': 'ActionButton'}),
      ),
      throwsA(isA<EjectException>()),
    );
    await eject(workspace, ['dialog']);
    expect(
      file('lib/coil/dialog/src/dialog.dart').readAsStringSync(),
      contains('CoilButton.icon('),
    );
  });

  test('the CLI reports missing dependencies and updates by alias', () async {
    file('pubspec.yaml').writeAsStringSync('''
name: "app"
dependencies:
  coil: any
  flutter:
    sdk: flutter
  motor: any
''');
    final out = StringBuffer();
    expect(await ejectCommand(['combobox'], appRoot: root, out: out), 0);
    expect(out.toString(), contains('package:app/coil.dart'));
    expect(out.toString(), contains('flutter pub add motor_widgets\n'));
    expect(await updateCommand(['combobox'], appRoot: root, out: out), 0);
    expect(out.toString(), contains('up to date'));
  });
}
