// Releases the versions in the packages' pubspec.yaml files: checks, git
// tags, push, pub.dev.
//
//   dart run tool/release.dart            release
//   dart run tool/release.dart --dry-run  checks + `pub publish --dry-run` only
//   dart run tool/release.dart --force    publish without pub's confirmation
//
// A package is released when pub.dev does not have its pubspec version yet;
// the others are skipped. Steps (each one stops the release on failure):
//   1. On `master`, clean working tree, not behind origin/master.
//   2. Each released package's CHANGELOG has `## <version>` and its LICENSE
//      has no TO-DO, generated code is up to date, `dart format` changes
//      nothing, `dart analyze` is clean, tests pass.
//   3. Tag HEAD `<package>-v<version>` for each released package. A tag left
//      on another commit by a failed release is moved to HEAD: its version is
//      not on pub.dev, so it was never released.
//   4. Push master if ahead of origin, and the tags origin lacks or that
//      moved.
//   5. `dart pub publish` each released package, dependencies first.

import 'dart:convert';
import 'dart:io';

const _branch = 'master';
const _remote = 'origin';
const _workspace = 'dio_graphql_workspace';

/// Publishable packages, dependencies first.
const _packages = ['dio_graphql', 'dio_graphql_generator'];

/// Workspace members whose tests run before a release.
const _testDirs = [
  'packages/dio_graphql',
  'packages/dio_graphql_generator',
  'example',
];

/// Workspace members that run build_runner.
const _generateDirs = ['example'];

class _Package {
  _Package(this.name, this.version, {required this.published});

  final String name;
  final String version;
  final bool published;

  String get dir => 'packages/$name';
  String get tag => '$name-v$version';
}

Future<void> main(List<String> args) async {
  final dryRun = args.contains('--dry-run');
  final force = args.contains('--force');
  final unknown = args.where((a) => a != '--dry-run' && a != '--force');
  if (unknown.isNotEmpty) _fail('Unknown arguments: ${unknown.join(' ')}');

  if (!File('pubspec.yaml').existsSync() ||
      !File('pubspec.yaml').readAsStringSync().contains('name: $_workspace')) {
    _fail('Run this from the repository root.');
  }

  final packages = <_Package>[];
  for (final name in _packages) {
    final version = _pubspecVersion('packages/$name');
    final published = await _publishedVersions(name);
    packages.add(
      _Package(name, version, published: published.contains(version)),
    );
  }
  final release = packages.where((p) => !p.published).toList();
  _step('Releasing${dryRun ? ' (dry run)' : ''}');
  for (final p in packages) {
    _info(
      '${p.name} ${p.version}'
      '${p.published ? ': already on pub.dev, skipped' : ''}',
    );
  }
  if (release.isEmpty) {
    _step('Nothing to release. Bump a version in a package pubspec first.');
    return;
  }

  // 1. Git state.
  final branch = _git(['rev-parse', '--abbrev-ref', 'HEAD']);
  if (branch != _branch) _fail('On branch "$branch"; switch to $_branch.');
  _ensureClean('Working tree has uncommitted changes. Commit or stash them.');
  _run('git', ['fetch', _remote, _branch, '--tags']);
  final behind = _git(['rev-list', '--count', 'HEAD..$_remote/$_branch']);
  if (behind != '0') {
    _fail(
      '$_branch is $behind commit(s) behind $_remote/$_branch. Pull first.',
    );
  }

  // 2. Project checks.
  for (final p in release) {
    if (!RegExp(
      '^## ${RegExp.escape(p.version)}\\s*\$',
      multiLine: true,
    ).hasMatch(File('${p.dir}/CHANGELOG.md').readAsStringSync())) {
      _fail('${p.dir}/CHANGELOG.md has no "## ${p.version}" section.');
    }
    // pub.dev rejects a LICENSE that still has the template's TO-DO.
    final license = File('${p.dir}/LICENSE');
    if (!license.existsSync() || license.readAsStringSync().contains('TODO')) {
      _fail('${p.dir}/LICENSE is missing or still has a TODO placeholder.');
    }
  }
  for (final dir in _generateDirs) {
    _run(_dart, [..._dartPrefix, 'run', 'build_runner', 'build'], dir: dir);
  }
  _ensureClean('Generated code is out of date. Commit the regenerated files.');
  _run(_dart, [..._dartPrefix, 'format', '--set-exit-if-changed', '.']);
  _run(_dart, [..._dartPrefix, 'analyze', '--fatal-infos', '.']);
  for (final dir in _testDirs) {
    _run(_dart, [..._dartPrefix, 'test'], dir: dir);
  }

  // 3. Tags.
  final head = _git(['rev-parse', 'HEAD']);
  final tagCommits = {
    for (final p in release)
      p.tag: _gitOrNull(['rev-parse', '${p.tag}^{commit}']),
  };
  final moved = {
    for (final MapEntry(key: tag, value: commit) in tagCommits.entries)
      if (commit != null && commit != head) tag,
  };

  if (dryRun) {
    for (final p in release) {
      _step('Dry run: checking ${p.name}');
      _run(_dart, [..._dartPrefix, 'pub', 'publish', '--dry-run'], dir: p.dir);
    }
    _step('Dry run done. A real run would:');
    for (final p in release) {
      if (moved.contains(p.tag)) {
        _info('move tag ${p.tag} from ${tagCommits[p.tag]} to HEAD');
      } else if (tagCommits[p.tag] == null) {
        _info('tag HEAD as ${p.tag}');
      }
    }
    _info('push $_branch and the tags to $_remote if missing');
    for (final p in release) {
      _info('publish ${p.name} ${p.version} to pub.dev');
    }
    return;
  }

  for (final p in release) {
    if (tagCommits[p.tag] == null || moved.contains(p.tag)) {
      _run('git', [
        'tag',
        if (moved.contains(p.tag)) '--force',
        '-a',
        p.tag,
        '-m',
        'Release ${p.name} ${p.version}',
      ]);
      _info(
        moved.contains(p.tag)
            ? 'Moved tag ${p.tag} from ${tagCommits[p.tag]} to HEAD'
            : 'Tagged HEAD as ${p.tag}',
      );
    } else {
      _info('Tag ${p.tag} already points at HEAD');
    }
  }

  // 4. Push.
  final ahead = _git(['rev-list', '--count', '$_remote/$_branch..HEAD']);
  if (ahead != '0') {
    _run('git', ['push', _remote, _branch]);
  } else {
    _info('$_remote/$_branch is up to date');
  }
  for (final p in release) {
    final remoteTag = _git([
      'ls-remote',
      '--tags',
      _remote,
      'refs/tags/${p.tag}',
    ]);
    if (remoteTag.isEmpty || moved.contains(p.tag)) {
      _run('git', [
        'push',
        if (moved.contains(p.tag)) '--force',
        _remote,
        'refs/tags/${p.tag}',
      ]);
    } else {
      _info('$_remote already has tag ${p.tag}');
    }
  }

  // 5. Publish, dependencies first.
  for (final p in release) {
    _step('Publishing ${p.name} ${p.version} to pub.dev');
    await _runInteractive(_dart, [
      ..._dartPrefix,
      'pub',
      'publish',
      if (force) '--force',
    ], dir: p.dir);
  }

  _step('Released ${release.map((p) => '${p.name} ${p.version}').join(', ')}');
}

String _pubspecVersion(String dir) {
  final match = RegExp(
    r'^version:\s*(\S+)',
    multiLine: true,
  ).firstMatch(File('$dir/pubspec.yaml').readAsStringSync());
  if (match == null) _fail('No version: in $dir/pubspec.yaml.');
  return match.group(1)!;
}

/// Versions of [package] on pub.dev; empty if it was never published.
///
/// Fails if pub.dev can't be reached, since every package would otherwise
/// look unreleased.
Future<Set<String>> _publishedVersions(String package) async {
  final client = HttpClient();
  try {
    final request = await client.getUrl(
      Uri.https('pub.dev', '/api/packages/$package'),
    );
    final response = await request.close();
    final body = await response.transform(utf8.decoder).join();
    if (response.statusCode == 404) return {};
    if (response.statusCode != 200) {
      _fail('pub.dev answered ${response.statusCode} for $package.');
    }
    final json = jsonDecode(body) as Map<String, dynamic>;
    return {
      for (final v in json['versions'] as List)
        (v as Map<String, dynamic>)['version'] as String,
    };
  } on IOException catch (e) {
    _fail('Could not check pub.dev for $package: $e');
  } finally {
    client.close();
  }
}

final bool _hasFvm =
    File('.fvmrc').existsSync() &&
    () {
      try {
        return Process.runSync('fvm', [
              '--version',
            ], runInShell: true).exitCode ==
            0;
      } on ProcessException {
        return false;
      }
    }();

String get _dart => _hasFvm ? 'fvm' : 'dart';
List<String> get _dartPrefix => _hasFvm ? ['dart'] : [];

void _ensureClean(String message) {
  final status = _git(['status', '--porcelain']);
  if (status.isNotEmpty) _fail('$message\n$status');
}

String _git(List<String> args) {
  final result = Process.runSync('git', args, runInShell: true);
  if (result.exitCode != 0) {
    _fail('git ${args.join(' ')} failed:\n${result.stderr}');
  }
  return (result.stdout as String).trim();
}

String? _gitOrNull(List<String> args) {
  final result = Process.runSync('git', args, runInShell: true);
  return result.exitCode == 0 ? (result.stdout as String).trim() : null;
}

void _run(String exe, List<String> args, {String? dir}) {
  stdout.writeln('\n>>> ${dir == null ? '' : '($dir) '}$exe ${args.join(' ')}');
  final result = Process.runSync(
    exe,
    args,
    runInShell: true,
    workingDirectory: dir,
  );
  stdout.write(result.stdout);
  stderr.write(result.stderr);
  if (result.exitCode != 0) {
    _fail('"$exe ${args.join(' ')}" exited with code ${result.exitCode}.');
  }
}

Future<void> _runInteractive(
  String exe,
  List<String> args, {
  String? dir,
}) async {
  stdout.writeln('\n>>> ${dir == null ? '' : '($dir) '}$exe ${args.join(' ')}');
  final process = await Process.start(
    exe,
    args,
    runInShell: true,
    workingDirectory: dir,
    mode: ProcessStartMode.inheritStdio,
  );
  final code = await process.exitCode;
  if (code != 0) _fail('"$exe ${args.join(' ')}" exited with code $code.');
}

void _step(String message) => stdout.writeln('\n🚀 $message');

void _info(String message) => stdout.writeln('   $message');

Never _fail(String message) {
  stderr.writeln('\n❌ $message');
  exit(1);
}
