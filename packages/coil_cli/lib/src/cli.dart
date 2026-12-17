import 'dart:io';

import 'package:args/args.dart';
import 'package:coil_cli/src/coil_source.dart';
import 'package:coil_cli/src/dart_source.dart';
import 'package:coil_cli/src/manifest.dart';
import 'package:coil_cli/src/operations.dart';
import 'package:coil_cli/src/transform.dart';
import 'package:package_config/package_config.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

/// Runs `dart run coil_cli:eject` and returns the process exit code.
Future<int> ejectCommand(
  List<String> arguments, {
  String? appRoot,
  StringSink? out,
}) => _run(out ?? stdout, () async {
  final parser = ArgParser()
    ..addFlag(
      'list',
      abbr: 'l',
      negatable: false,
      help: 'List available components.',
    )
    ..addFlag('all', negatable: false, help: 'Eject every component.')
    ..addOption(
      'prefix',
      help:
          'Replace "Coil" in symbol names (e.g. CoilButton → AcmeButton) and '
          'prefix file names (acme_button.dart). Fixed by the first eject.',
    )
    ..addMultiOption(
      'rename',
      help:
          'Rename a single symbol (e.g. CoilButton=PrimaryButton). '
          'Can be passed multiple times.',
    )
    ..addOption(
      'library',
      help:
          'Name of the generated app library (e.g. acme → lib/acme.dart). '
          'Defaults to the prefix in snake_case, or coil.',
    )
    ..addOption(
      'into',
      help:
          'Target directory inside lib/, relative to the app root. '
          'Defaults to the library path without .dart (e.g. lib/coil).',
    )
    ..addFlag(
      'force',
      negatable: false,
      help: 'Replace an earlier eject, discarding local edits.',
    )
    ..addFlag(
      'help',
      abbr: 'h',
      negatable: false,
      help: 'Print this usage information.',
    );
  final args = parser.parse(arguments);
  final o = out ?? stdout;
  final root = appRoot ?? Directory.current.path;
  if (args.flag('help') ||
      (!args.flag('list') && !args.flag('all') && args.rest.isEmpty)) {
    o
      ..writeln('Copy Coil components into your app for local customization.')
      ..writeln()
      ..writeln('Usage: dart run coil_cli:eject <component>... [options]')
      ..writeln('       dart run coil_cli:eject --all [options]')
      ..writeln('       dart run coil_cli:eject --list')
      ..writeln()
      ..writeln(parser.usage);
    return args.flag('help') ? 0 : 64;
  }
  final coil = await resolveCoil(root);
  if (args.flag('list')) {
    final ejected = Manifest.read(root).components;
    o.writeln('Coil ${coil.version} components (* = ejected):');
    for (final component in coil.components.values) {
      final libraries = component.libraries
          .map(p.basenameWithoutExtension)
          .where((l) => l != component.name);
      o.writeln(
        '${ejected.containsKey(component.name) ? '*' : ' '} '
        '${component.name}'
        '${libraries.isEmpty ? '' : ' (also ${libraries.join(', ')})'}',
      );
    }
    return 0;
  }
  final renames = <String, String>{};
  for (final rename in args.multiOption('rename')) {
    final parts = rename.split('=');
    if (parts.length != 2 || parts.any((s) => s.isEmpty)) {
      throw EjectException(
        '--rename expects From=To (e.g. CoilButton=MyButton).',
      );
    }
    renames[parts[0]] = parts[1];
  }
  final workspace = await EjectWorkspace.open(coil, root);
  final ejected = await eject(
    workspace,
    args.flag('all') ? coil.components.keys : args.rest,
    options: EjectOptions(
      into: args.option('into'),
      library: args.option('library'),
      prefix: args.option('prefix'),
      renames: renames,
      force: args.flag('force'),
    ),
  );
  final manifest = Manifest.read(root);
  for (final name in ejected) {
    o.writeln(
      'Ejected $name from Coil ${coil.version} to '
      '${manifest.components[name]!.path}.',
    );
  }
  final file = File(p.join(root, 'pubspec.yaml'));
  final pubspec = loadYaml(file.readAsStringSync()) as YamlMap;
  final library = manifest.library!.replaceFirst(
    'lib/',
    'package:${pubspec['name']}/',
  );
  o.writeln(
    'Import $library '
    'instead of package:coil/coil.dart. Commit ${Manifest.path} and '
    '.coil/base/: they are the merge base for dart run coil_cli:update.',
  );
  // Once copied into lib/, these imports are direct dependencies of the app.
  final dependencies = pubspec['dependencies'] as YamlMap?;
  final missing = <String>{
    for (final name in ejected)
      for (final file in coil.component(name).files)
        for (final (_, uri) in directiveUris(coil.unit(file)))
          if (uri.startsWith('package:')) Uri.parse(uri).pathSegments.first,
  }..removeAll(dependencies?.keys ?? const []);
  if (missing.isNotEmpty) {
    o.writeln(
      'Declare the packages imported by your copies as direct dependencies:\n'
      '  flutter pub add ${(missing.toList()..sort()).join(' ')}',
    );
  }
  return 0;
});

/// Runs `dart run coil_cli:update` and returns the process exit code.
///
/// Returns `0` when all files merge cleanly, or `1` when any file needs manual
/// attention.
Future<int> updateCommand(
  List<String> arguments, {
  String? appRoot,
  StringSink? out,
}) => _run(out ?? stdout, () async {
  final parser = ArgParser()
    ..addFlag(
      'dry-run',
      abbr: 'n',
      negatable: false,
      help: 'Show what would change without writing anything.',
    )
    ..addFlag(
      'help',
      abbr: 'h',
      negatable: false,
      help: 'Print this usage information.',
    );
  final args = parser.parse(arguments);
  final o = out ?? stdout;
  final root = appRoot ?? Directory.current.path;
  if (args.flag('help')) {
    o
      ..writeln(
        'Merge upstream Coil changes into your ejected components '
        '(all of them if none are named).',
      )
      ..writeln()
      ..writeln('Usage: dart run coil_cli:update [<component>...] [options]')
      ..writeln()
      ..writeln(parser.usage);
    return 0;
  }
  final coil = await resolveCoil(root);
  final manifest = Manifest.read(root);
  final ejected = manifest.components;
  final names = args.rest.isEmpty
      ? ejected.keys
      : {
          for (final name in args.rest)
            if (ejected.containsKey(name)) name else coil.component(name).name,
        };
  if (names.isEmpty) {
    o.writeln('Nothing is ejected.');
    return 0;
  }
  final dryRun = args.flag('dry-run');
  for (final name in names) {
    if (!ejected.containsKey(name)) {
      throw EjectException('$name is not ejected.');
    }
    if (!coil.components.containsKey(name)) {
      final message =
          '$name: no longer in Coil; keeping the local copy in '
          '${ejected[name]!.path}.';
      if (args.rest.isNotEmpty) throw EjectException(message);
      o.writeln(message);
      // Old ejections may have a doc-only import of their former library.
      // Don't silently edit a component the user now maintains.
      for (final MapEntry(key: from, value: file)
          in ejected[name]!.files.entries) {
        if (from.contains('/')) continue;
        final copy = manifest.copy(name, file.path);
        final directive = "/// @docImport 'package:coil/$from';";
        if (copy.existsSync() && copy.readAsLinesSync().contains(directive)) {
          o.writeln(
            '  Remove the obsolete "$directive" line from '
            '${p.relative(copy.path, from: root)}.',
          );
        }
      }
    }
  }
  var attention = false;
  final workspace = await EjectWorkspace.open(coil, root);
  final available = names.where(coil.components.containsKey);
  if (available.isEmpty) {
    // Nothing to merge, but the barrel still hides the old upstream names.
    await workspace.checkExports(manifest, ejected.keys.toSet());
    if (!dryRun) {
      manifest.writeLibrary(
        coil,
        manifest.naming.prefix == null ? null : await workspace.foundation(),
      );
    }
  }
  for (final name in available) {
    final result = await update(workspace, name, dryRun: dryRun);
    o.writeln(
      '${result.component}: ${result.from.join(', ')} → ${result.to}'
      '${dryRun ? ' (dry run)' : ''}',
    );
    for (final MapEntry(key: file, value: outcome) in result.files.entries) {
      if (outcome != FileUpdate.unchanged) {
        o.writeln('  ${_describe(outcome, dryRun)}: ${result.paths[file]}');
      }
    }
    if (result.files.values.every((f) => f == FileUpdate.unchanged)) {
      o.writeln('  up to date');
    }
    if (dryRun && result.diff.isNotEmpty) o.write(result.diff);
    if (result.needsAttention.isNotEmpty) {
      attention = true;
      if (!dryRun) {
        o.writeln(
          '  Resolve the conflict markers, then run dart run coil_cli:update '
          'again. These files keep their old base until they merge cleanly.',
        );
      }
    }
  }
  return attention ? 1 : 0;
});

String _describe(FileUpdate outcome, bool dryRun) => switch (outcome) {
  FileUpdate.unchanged => 'unchanged',
  FileUpdate.merged => dryRun ? 'would merge' : 'merged',
  FileUpdate.added => dryRun ? 'would add' : 'added',
  FileUpdate.removed => dryRun ? 'would remove' : 'removed',
  FileUpdate.conflict => 'CONFLICT',
  FileUpdate.removedButEdited => 'removed upstream, kept your edits',
  FileUpdate.deletedButChanged => 'changed upstream, you deleted it',
};

/// Resolves the Coil package for the app at [appRoot].
///
/// Looks up `coil` in the app's package config so path, git, and hosted
/// dependencies all work.
Future<CoilSource> resolveCoil(String appRoot) async {
  if (!File(p.join(appRoot, 'pubspec.yaml')).existsSync()) {
    throw EjectException("Run this from your app's root (no pubspec.yaml).");
  }
  final config = await findPackageConfig(Directory(appRoot));
  final coil = config?['coil'];
  if (coil == null) {
    throw EjectException(
      "Couldn't find coil in the package config. Add it to your "
      'dependencies and run flutter pub get.',
    );
  }
  return CoilSource(p.fromUri(coil.root));
}

Future<int> _run(StringSink out, Future<int> Function() body) async {
  try {
    return await body();
  } on EjectException catch (e) {
    (out == stdout ? stderr : out).writeln(e.message);
    return 1;
  } on FormatException catch (e) {
    (out == stdout ? stderr : out).writeln(e.message);
    return 64;
  }
}
