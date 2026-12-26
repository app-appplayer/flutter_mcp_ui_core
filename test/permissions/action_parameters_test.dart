import 'package:flutter_mcp_ui_core/flutter_mcp_ui_core.dart';
import 'package:flutter_test/flutter_test.dart';

/// Holds the checker to the parameters an action really carries
/// (MCP UI DSL 04 §4.12, 08 §8.4.2): every spelling of what is run or
/// reached is weighed.
void main() {
  PermissionResult check(String action, Map<String, dynamic> params,
          Map<String, dynamic> declaration) =>
      PermissionRules.check(
          action, params, PermissionsConfig.fromJson(declaration));

  group('client.exec weighs what is run', () {
    Map<String, dynamic> exec(Map<String, dynamic> settings) => {
          'system.exec': {
            'commands': ['git', 'ls'],
            ...settings,
          },
        };

    test('arguments in the args list are held to denyArgs', () {
      final declaration = exec({
        'args': {
          'deny': ['push']
        }
      });
      expect(
          check('client.exec', {
            'command': 'git',
            'args': ['push']
          }, declaration)
              .allowed,
          isFalse);
      expect(check('client.exec', {'command': 'git push'}, declaration).allowed,
          isFalse);
      expect(
          check('client.exec', {
            'command': 'git',
            'args': ['status']
          }, declaration)
              .allowed,
          isTrue);
    });

    test('arguments in the args list are held to allowPatterns', () {
      final declaration = exec({
        'args': {
          'allowPatterns': [r'^-[a-z]+$']
        }
      });
      expect(
          check('client.exec', {
            'command': 'ls',
            'args': ['-la']
          }, declaration)
              .allowed,
          isTrue);
      expect(
          check('client.exec', {
            'command': 'ls',
            'args': ['-la', '/etc']
          }, declaration)
              .allowed,
          isFalse);
    });

    test('a quoted argument is weighed as the host receives it', () {
      final declaration = exec({
        'args': {
          'deny': ['push']
        }
      });
      expect(
          check('client.exec', {'command': 'git "push"'}, declaration).allowed,
          isFalse);
    });

    test(
        'shell metacharacters are refused in the args list where argument '
        'patterns are declared', () {
      bool allows(Map<String, dynamic> declaration) => check('client.exec', {
            'command': 'ls',
            'args': ['a;rm']
          }, declaration)
              .allowed;
      expect(
          allows(exec({
            'args': {
              'allowPatterns': [r'.*']
            }
          })),
          isFalse);
      expect(allows(exec({})), isTrue);
    });

    test('with an args list the command is the executable, whole', () {
      expect(
          check('client.exec', {
            'command': 'ls -la',
            'args': ['x']
          }, exec({}))
              .allowed,
          isFalse);
      expect(
          check('client.exec', {'command': 'ls', 'args': <String>[]}, exec({}))
              .allowed,
          isTrue);
      expect(check('client.exec', {'command': 'lsx'}, exec({})).allowed,
          isFalse);
    });

    test('an entry of several words admits the commands that begin with it',
        () {
      final declaration = {
        'system.exec': {
          'commands': ['git status']
        }
      };
      expect(
          check('client.exec', {
            'command': 'git',
            'args': ['status', '-s']
          }, declaration)
              .allowed,
          isTrue);
      expect(
          check('client.exec', {'command': 'git status -s'}, declaration)
              .allowed,
          isTrue);
      expect(
          check('client.exec', {
            'command': 'git',
            'args': ['push']
          }, declaration)
              .allowed,
          isFalse);
    });

    test('the working directory is weighed under cwd and workingDir', () {
      final declaration = exec({
        'allowedWorkingDirs': ['./work']
      });
      expect(
          check('client.exec', {'command': 'ls', 'cwd': './work/a'},
                  declaration)
              .allowed,
          isTrue);
      expect(
          check('client.exec', {'command': 'ls', 'cwd': './elsewhere'},
                  declaration)
              .allowed,
          isFalse);
      expect(
          check('client.exec', {'command': 'ls', 'workingDir': './elsewhere'},
                  declaration)
              .allowed,
          isFalse);
      expect(
          check(
                  'client.exec',
                  {
                    'command': 'ls',
                    'cwd': './elsewhere',
                    'workingDir': './work',
                  },
                  declaration)
              .allowed,
          isFalse);
      expect(
          check('client.exec', {'command': 'ls', 'cwd': 7}, declaration)
              .allowed,
          isFalse);
    });
  });

  group('a path is inside an allowed path by whole segments', () {
    final read = {
      'file.read': {
        'paths': ['./data']
      }
    };

    test('a sibling whose name starts with the allowed one is outside', () {
      expect(
          check('client.readFile', {'path': './database_secret/x'}, read)
              .allowed,
          isFalse);
      expect(check('client.readFile', {'path': './data.bak'}, read).allowed,
          isFalse);
      expect(
          check('client.listFiles', {'path': './data-old'}, read).allowed,
          isFalse);
      expect(
          check('client.writeFile', {
            'path': './output2/a.txt',
            'content': 'a'
          }, {
            'file.write': {
              'paths': ['./output']
            }
          }).allowed,
          isFalse);
    });

    test('the allowed path itself and what is under it are inside', () {
      expect(
          check('client.listFiles', {'path': './data'}, read).allowed, isTrue);
      expect(
          check('client.listFiles', {'path': './data/'}, read).allowed, isTrue);
      expect(
          check('client.readFile', {'path': 'data/in/rows.csv'}, read).allowed,
          isTrue);
      expect(
          check('client.readFile', {'path': './data/a.json'}, {
            'file.read': {
              'paths': ['./data/']
            }
          }).allowed,
          isTrue);
      expect(
          check('client.readFile', {'path': '/srv/app/a.json'}, {
            'file.read': {
              'paths': ['/srv/app']
            }
          }).allowed,
          isTrue);
      expect(
          check('client.readFile', {'path': '/srv/application/a.json'}, {
            'file.read': {
              'paths': ['/srv/app']
            }
          }).allowed,
          isFalse);
    });

    test('an entry of * admits any path', () {
      expect(
          check('client.readFile', {'path': '/anywhere/a.json'}, {
            'file.read': {
              'paths': ['*']
            }
          }).allowed,
          isTrue);
    });

    test('a working directory is held the same way', () {
      expect(
          check('client.exec', {
            'command': 'ls',
            'cwd': './workshop'
          }, {
            'system.exec': {
              'commands': ['ls'],
              'allowedWorkingDirs': ['./work']
            }
          }).allowed,
          isFalse);
    });
  });

  group('client.saveFile names no path', () {
    final write = {
      'file.write': {
        'paths': ['./output'],
        'extensions': ['txt'],
        'maxSize': 4
      }
    };

    test('it is admitted where file.write is declared', () {
      final result = check('client.saveFile', {'content': 'abcd'}, write);
      expect(result.allowed, isTrue);
      expect(
          result.requiresConfirmation,
          check('client.writeFile',
                  {'path': './output/a.txt', 'content': 'abcd'}, write)
              .requiresConfirmation);
    });

    test('it is refused where file.write is not declared', () {
      expect(
          check('client.saveFile', {'content': 'abcd'}, {
            'file.read': {
              'paths': ['./output']
            }
          }).allowed,
          isFalse);
      expect(
          PermissionRules.check('client.saveFile', {'content': 'a'}, null)
              .allowed,
          isFalse);
    });

    test('an object and an array are measured as their JSON', () {
      final checker = PermissionChecker(PermissionsConfig.fromJson({
        'file.write': {
          'paths': ['/d'],
          'maxSize': 8,
        },
      }));
      bool admits(Object content) => checker.checkAction('client.writeFile',
          {'path': '/d/a.json', 'content': content}).allowed;
      expect(admits({'a': 12}), isTrue);
      expect(admits({'a': 123}), isFalse);
      expect(admits(<Object?>['abcdefghijk']), isFalse);
    });

    test('its content is held to maxSize before the chooser opens', () {
      expect(check('client.saveFile', {'content': 'abcde'}, write).allowed,
          isFalse);
      expect(
          check('client.saveFile',
                  {'content': 'AAECAwQ=', 'encoding': 'base64'}, write)
              .allowed,
          isFalse);
    });

    test('a path the request carries is weighed as a write to it', () {
      expect(
          check('client.saveFile', {'path': './output/a.txt', 'content': 'a'},
                  write)
              .allowed,
          isTrue);
      expect(
          check('client.saveFile',
                  {'path': './elsewhere/a.txt', 'content': 'a'}, write)
              .allowed,
          isFalse);
      expect(
          check('client.saveFile', {'path': './output/a.bin', 'content': 'a'},
                  write)
              .allowed,
          isFalse);
    });

    test('client.writeFile still needs its path', () {
      expect(check('client.writeFile', {'content': 'a'}, write).allowed,
          isFalse);
    });
  });

  group('whether a category waits for consent', () {
    test('a write waits unless the declaration says otherwise, as the '
        'checker weighs it', () {
      final declared = PermissionsConfig.fromJson({
        'file.write': {
          'allowedPaths': ['/workspace'],
        },
      });
      final checked = PermissionChecker(declared).checkAction(
          'client.writeFile', {'path': '/workspace/a.txt', 'content': 'x'});

      expect(checked.allowed, isTrue);
      expect(checked.requiresConfirmation, isTrue);
      expect(PermissionRules.asksConsent('file.write', declared), isTrue);
    });

    test('a write whose declaration turns confirmation off does not wait',
        () {
      final declared = PermissionsConfig.fromJson({
        'file.write': {
          'allowedPaths': ['/workspace'],
          'requireConfirmation': false,
        },
      });

      expect(PermissionRules.asksConsent('file.write', declared), isFalse);
    });

    test('a read does not wait unless the declaration asks for it', () {
      final declared = PermissionsConfig.fromJson({
        'file.read': {
          'allowedPaths': ['/workspace'],
        },
      });

      expect(PermissionRules.asksConsent('file.read', declared), isFalse);
    });
  });
}
