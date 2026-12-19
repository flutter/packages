// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';
import 'dart:convert';

import 'package:cross_file_android/src/android_library.g.dart' as android;
import 'package:cross_file_android/src/android_scoped_storage_cross_file.dart';
import 'package:cross_file_platform_interface/cross_file_platform_interface.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/annotations.dart';
import 'package:mockito/mockito.dart';

import 'android_scoped_storage_cross_file_test.mocks.dart';

@GenerateMocks(<Type>[
  android.ContentResolver,
  android.DocumentFile,
  android.InputStream,
  android.OutputStream,
])
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    android.PigeonOverrides.pigeon_reset();
  });

  test('lastModified', () async {
    final mockDocumentFile = MockDocumentFile();
    const lastModified = 123;
    when(mockDocumentFile.lastModified()).thenAnswer((_) async => lastModified);

    const uri = 'uri';
    android.PigeonOverrides.documentFile_fromSingleUri = ({required String singleUri}) {
      expect(singleUri, uri);
      return mockDocumentFile;
    };

    final file = AndroidScopedStorageXFile(
      const PlatformScopedStorageXFileCreationParams(uri: uri),
    );

    expect(await file.lastModified(), DateTime.fromMillisecondsSinceEpoch(lastModified));
  });

  test('length', () async {
    final mockDocumentFile = MockDocumentFile();
    const length = 123;
    when(mockDocumentFile.length()).thenAnswer((_) async => length);

    const uri = 'uri';
    android.PigeonOverrides.documentFile_fromSingleUri = ({required String singleUri}) {
      expect(singleUri, uri);
      return mockDocumentFile;
    };

    final file = AndroidScopedStorageXFile(
      const PlatformScopedStorageXFileCreationParams(uri: uri),
    );

    expect(await file.length(), length);
  });

  group('openRead', () {
    test('openRead finishes successfully', () async {
      final testBytes = Uint8List.fromList([0, 1, 2]);

      final mockDocumentFile = MockDocumentFile();

      const uri = 'uri';
      android.PigeonOverrides.documentFile_fromSingleUri = ({required String singleUri}) {
        expect(singleUri, uri);
        return mockDocumentFile;
      };

      final mockInputStream = MockInputStream();
      setUpInputStreamWithBytes(mockInputStream, testBytes);

      final mockContentResolver = MockContentResolver();
      when(mockContentResolver.openInputStream(uri)).thenAnswer((_) async => mockInputStream);
      android.PigeonOverrides.contentResolver_instance = mockContentResolver;

      final file = AndroidScopedStorageXFile(
        const PlatformScopedStorageXFileCreationParams(uri: uri),
      );

      expect(combineLists(await file.openRead().toList()), testBytes);
      verify(mockInputStream.close()).called(1);
    });

    test('openRead finishes successfully with file larger than max array len', () async {
      final testBytes = Uint8List.fromList(
        List.filled(AndroidScopedStorageXFile.maxByteArrayLen + 1, 0),
      );

      final mockDocumentFile = MockDocumentFile();

      const uri = 'uri';
      android.PigeonOverrides.documentFile_fromSingleUri = ({required String singleUri}) {
        expect(singleUri, uri);
        return mockDocumentFile;
      };

      final mockInputStream = MockInputStream();
      setUpInputStreamWithBytes(mockInputStream, testBytes);

      final mockContentResolver = MockContentResolver();
      when(mockContentResolver.openInputStream(uri)).thenAnswer((_) async => mockInputStream);
      android.PigeonOverrides.contentResolver_instance = mockContentResolver;

      final file = AndroidScopedStorageXFile(
        const PlatformScopedStorageXFileCreationParams(uri: uri),
      );

      expect(combineLists(await file.openRead().toList()), testBytes);
    });

    test(
      'openRead finishes successfully with file larger than max array len and end is set',
      () async {
        final testBytes = Uint8List.fromList(
          List.filled(AndroidScopedStorageXFile.maxByteArrayLen + 1, 0),
        );

        final mockDocumentFile = MockDocumentFile();

        const uri = 'uri';
        android.PigeonOverrides.documentFile_fromSingleUri = ({required String singleUri}) {
          expect(singleUri, uri);
          return mockDocumentFile;
        };

        final mockInputStream = MockInputStream();
        setUpInputStreamWithBytes(mockInputStream, testBytes);

        final mockContentResolver = MockContentResolver();
        when(mockContentResolver.openInputStream(uri)).thenAnswer((_) async => mockInputStream);
        android.PigeonOverrides.contentResolver_instance = mockContentResolver;

        final file = AndroidScopedStorageXFile(
          const PlatformScopedStorageXFileCreationParams(uri: uri),
        );

        expect(
          combineLists(
            await file.openRead(0, AndroidScopedStorageXFile.maxByteArrayLen + 1).toList(),
          ),
          testBytes,
        );
      },
    );

    test('openRead finishes successfully with subset of array', () async {
      final testBytes = Uint8List.fromList(<int>[0, 0, 0, 1, 1, 1, 0, 0, 0]);

      final mockDocumentFile = MockDocumentFile();

      const uri = 'uri';
      android.PigeonOverrides.documentFile_fromSingleUri = ({required String singleUri}) {
        expect(singleUri, uri);
        return mockDocumentFile;
      };

      final mockInputStream = MockInputStream();
      setUpInputStreamWithBytes(mockInputStream, testBytes);

      final mockContentResolver = MockContentResolver();
      when(mockContentResolver.openInputStream(uri)).thenAnswer((_) async => mockInputStream);
      android.PigeonOverrides.contentResolver_instance = mockContentResolver;

      final file = AndroidScopedStorageXFile(
        const PlatformScopedStorageXFileCreationParams(uri: uri),
      );

      expect(combineLists(await file.openRead(3, 6).toList()), <int>[1, 1, 1]);
    });
  });

  test('readAsBytes', () async {
    final testBytes = Uint8List.fromList([0, 1, 2]);

    final mockDocumentFile = MockDocumentFile();
    when(mockDocumentFile.length()).thenAnswer((_) async => testBytes.length);

    const uri = 'uri';
    android.PigeonOverrides.documentFile_fromSingleUri = ({required String singleUri}) {
      expect(singleUri, uri);
      return mockDocumentFile;
    };

    final mockInputStream = MockInputStream();
    when(mockInputStream.readAllBytes()).thenAnswer((_) async => testBytes);
    when(mockInputStream.close()).thenAnswer((_) async {});

    final mockContentResolver = MockContentResolver();
    when(mockContentResolver.openInputStream(uri)).thenAnswer((_) async => mockInputStream);
    android.PigeonOverrides.contentResolver_instance = mockContentResolver;

    final file = AndroidScopedStorageXFile(
      const PlatformScopedStorageXFileCreationParams(uri: uri),
    );

    expect(await file.readAsBytes(), testBytes);
    verify(mockInputStream.close()).called(1);
  });

  test('readAsString', () async {
    const testString = 'Hello, World!';
    final Uint8List testBytes = utf8.encode(testString);

    final mockDocumentFile = MockDocumentFile();
    when(mockDocumentFile.length()).thenAnswer((_) async => testBytes.length);

    const uri = 'uri';
    android.PigeonOverrides.documentFile_fromSingleUri = ({required String singleUri}) {
      expect(singleUri, uri);
      return mockDocumentFile;
    };

    final mockInputStream = MockInputStream();
    setUpInputStreamWithBytes(mockInputStream, testBytes);

    final mockContentResolver = MockContentResolver();
    when(mockContentResolver.openInputStream(uri)).thenAnswer((_) async => mockInputStream);
    android.PigeonOverrides.contentResolver_instance = mockContentResolver;

    final file = AndroidScopedStorageXFile(
      const PlatformScopedStorageXFileCreationParams(uri: uri),
    );

    expect(await file.readAsString(), testString);
  });

  test('canRead', () async {
    final mockDocumentFile = MockDocumentFile();
    const canRead = false;
    when(mockDocumentFile.canRead()).thenAnswer((_) async => canRead);

    const uri = 'uri';
    android.PigeonOverrides.documentFile_fromSingleUri = ({required String singleUri}) {
      expect(singleUri, uri);
      return mockDocumentFile;
    };

    final file = AndroidScopedStorageXFile(
      const PlatformScopedStorageXFileCreationParams(uri: uri),
    );

    expect(await file.canRead(), canRead);
  });

  test('exists', () async {
    final mockDocumentFile = MockDocumentFile();
    when(mockDocumentFile.exists()).thenAnswer((_) async => true);
    when(mockDocumentFile.isFile()).thenAnswer((_) async => true);

    const uri = 'uri';
    android.PigeonOverrides.documentFile_fromSingleUri = ({required String singleUri}) {
      expect(singleUri, uri);
      return mockDocumentFile;
    };

    final file = AndroidScopedStorageXFile(
      const PlatformScopedStorageXFileCreationParams(uri: uri),
    );

    expect(await file.exists(), true);
  });

  test('name', () async {
    final mockDocumentFile = MockDocumentFile();
    const name = 'name';
    when(mockDocumentFile.getName()).thenAnswer((_) async => name);

    const uri = 'uri';
    android.PigeonOverrides.documentFile_fromSingleUri = ({required String singleUri}) {
      expect(singleUri, uri);
      return mockDocumentFile;
    };

    final file = AndroidScopedStorageXFile(
      const PlatformScopedStorageXFileCreationParams(uri: uri),
    );

    expect(await file.name(), name);
  });

  test('canWrite', () async {
    final mockDocumentFile = MockDocumentFile();
    const canWrite = true;
    when(mockDocumentFile.canWrite()).thenAnswer((_) async => canWrite);

    const uri = 'uri';
    android.PigeonOverrides.documentFile_fromSingleUri = ({required String singleUri}) {
      expect(singleUri, uri);
      return mockDocumentFile;
    };

    final file = AndroidScopedStorageXFile(
      const PlatformScopedStorageXFileCreationParams(uri: uri),
    );

    expect(await file.canWrite(), canWrite);
  });

  group('delete', () {
    test('delete completes normally', () async {
      final mockDocumentFile = MockDocumentFile();
      when(mockDocumentFile.delete()).thenAnswer((_) async => true);

      const uri = 'uri';
      android.PigeonOverrides.documentFile_fromSingleUri = ({required String singleUri}) {
        expect(singleUri, uri);
        return mockDocumentFile;
      };

      final file = AndroidScopedStorageXFile(
        const PlatformScopedStorageXFileCreationParams(uri: uri),
      );

      await expectLater(file.delete(const PlatformFileDeleteParams()), completes);
    });

    test('delete throws exception on false', () async {
      final mockDocumentFile = MockDocumentFile();
      when(mockDocumentFile.delete()).thenAnswer((_) async => false);

      const uri = 'uri';
      android.PigeonOverrides.documentFile_fromSingleUri = ({required String singleUri}) {
        expect(singleUri, uri);
        return mockDocumentFile;
      };

      final file = AndroidScopedStorageXFile(
        const PlatformScopedStorageXFileCreationParams(uri: uri),
      );

      await expectLater(file.delete(const PlatformFileDeleteParams()), throwsException);
    });
  });

  group('writeAsString', () {
    test('writeAsString completes normally', () async {
      const testString = 'Hello, World!';
      final Uint8List testBytes = utf8.encode(testString);

      final mockDocumentFile = MockDocumentFile();

      const uri = 'uri';
      android.PigeonOverrides.documentFile_fromSingleUri = ({required String singleUri}) {
        expect(singleUri, uri);
        return mockDocumentFile;
      };

      final mockOutputStream = MockOutputStream();
      final mockContentResolver = MockContentResolver();
      when(
        mockContentResolver.openOutputStreamWithMode(uri, 'wt'),
      ).thenAnswer((_) async => mockOutputStream);
      android.PigeonOverrides.contentResolver_instance = mockContentResolver;

      final file = AndroidScopedStorageXFile(
        const PlatformScopedStorageXFileCreationParams(uri: uri),
      );

      await file.writeAsString(const PlatformWriteAsStringParams(testString));

      verify(mockOutputStream.write(argThat(equals(testBytes)))).called(1);
      verify(mockOutputStream.flush()).called(1);
      verify(mockOutputStream.close()).called(1);
    });

    test(
      'writeAsString falls back to openOutputStream when openOutputStreamWithMode fails',
      () async {
        const testString = 'Hello, World!';
        final Uint8List testBytes = utf8.encode(testString);

        final mockDocumentFile = MockDocumentFile();

        const uri = 'uri';
        android.PigeonOverrides.documentFile_fromSingleUri = ({required String singleUri}) {
          expect(singleUri, uri);
          return mockDocumentFile;
        };

        final mockOutputStream = MockOutputStream();
        final mockContentResolver = MockContentResolver();
        when(
          mockContentResolver.openOutputStreamWithMode(uri, 'wt'),
        ).thenThrow(PlatformException(code: 'AndroidException'));
        when(mockContentResolver.openOutputStream(uri)).thenAnswer((_) async => mockOutputStream);
        android.PigeonOverrides.contentResolver_instance = mockContentResolver;

        final file = AndroidScopedStorageXFile(
          const PlatformScopedStorageXFileCreationParams(uri: uri),
        );

        await file.writeAsString(const PlatformWriteAsStringParams(testString));

        verify(mockOutputStream.write(argThat(equals(testBytes)))).called(1);
        verify(mockOutputStream.flush()).called(1);
        verify(mockOutputStream.close()).called(1);
      },
    );

    test('writeAsString does not open OutputStream when encoding throws', () async {
      const uri = 'uri';
      final mockDocumentFile = MockDocumentFile();
      android.PigeonOverrides.documentFile_fromSingleUri = ({required String singleUri}) {
        return mockDocumentFile;
      };

      final mockContentResolver = MockContentResolver();
      android.PigeonOverrides.contentResolver_instance = mockContentResolver;

      final file = AndroidScopedStorageXFile(
        const PlatformScopedStorageXFileCreationParams(uri: uri),
      );

      await expectLater(
        file.writeAsString(const PlatformWriteAsStringParams('héllo', encoding: ascii)),
        throwsArgumentError,
      );

      verifyNever(mockContentResolver.openOutputStream(any));
      verifyNever(mockContentResolver.openOutputStreamWithMode(any, any));
    });
  });

  group('openWrite', () {
    test('openWrite completes normally', () async {
      const testString = 'Hello, World!';
      final Uint8List testBytes = utf8.encode(testString);

      final mockDocumentFile = MockDocumentFile();

      const uri = 'uri';
      android.PigeonOverrides.documentFile_fromSingleUri = ({required String singleUri}) {
        expect(singleUri, uri);
        return mockDocumentFile;
      };

      final mockOutputStream = MockOutputStream();
      final mockContentResolver = MockContentResolver();
      when(
        mockContentResolver.openOutputStreamWithMode(uri, 'wt'),
      ).thenAnswer((_) async => mockOutputStream);
      android.PigeonOverrides.contentResolver_instance = mockContentResolver;

      final file = AndroidScopedStorageXFile(
        const PlatformScopedStorageXFileCreationParams(uri: uri),
      );

      final StreamSink<Uint8List> sink = file.openWrite(const PlatformOpenWriteParams());
      sink.add(testBytes);
      await sink.close();

      verify(mockOutputStream.write(argThat(equals(testBytes)))).called(1);
      verify(mockOutputStream.flush()).called(1);
      verify(mockOutputStream.close()).called(1);
    });

    test('openWrite falls back to openOutputStream when openOutputStreamWithMode fails', () async {
      const testString = 'Hello, World!';
      final Uint8List testBytes = utf8.encode(testString);

      final mockDocumentFile = MockDocumentFile();

      const uri = 'uri';
      android.PigeonOverrides.documentFile_fromSingleUri = ({required String singleUri}) {
        expect(singleUri, uri);
        return mockDocumentFile;
      };

      final mockOutputStream = MockOutputStream();
      final mockContentResolver = MockContentResolver();
      when(
        mockContentResolver.openOutputStreamWithMode(uri, 'wt'),
      ).thenThrow(PlatformException(code: 'AndroidException'));
      when(mockContentResolver.openOutputStream(uri)).thenAnswer((_) async => mockOutputStream);
      android.PigeonOverrides.contentResolver_instance = mockContentResolver;

      final file = AndroidScopedStorageXFile(
        const PlatformScopedStorageXFileCreationParams(uri: uri),
      );

      final StreamSink<Uint8List> sink = file.openWrite(const PlatformOpenWriteParams());
      sink.add(testBytes);
      await sink.close();

      verify(mockOutputStream.write(argThat(equals(testBytes)))).called(1);
      verify(mockOutputStream.flush()).called(1);
      verify(mockOutputStream.close()).called(1);
    });

    test('openWrite closes OutputStream when _AndroidStreamConsumer.addStream throws', () async {
      const uri = 'uri';
      final mockDocumentFile = MockDocumentFile();
      android.PigeonOverrides.documentFile_fromSingleUri = ({required String singleUri}) {
        return mockDocumentFile;
      };

      final mockOutputStream = MockOutputStream();
      when(mockOutputStream.write(any)).thenThrow(Exception('Disk full'));
      final mockContentResolver = MockContentResolver();
      when(
        mockContentResolver.openOutputStreamWithMode(uri, 'wt'),
      ).thenAnswer((_) async => mockOutputStream);
      android.PigeonOverrides.contentResolver_instance = mockContentResolver;

      final file = AndroidScopedStorageXFile(
        const PlatformScopedStorageXFileCreationParams(uri: uri),
      );

      final StreamSink<Uint8List> sink = file.openWrite(const PlatformOpenWriteParams());
      sink.add(Uint8List.fromList(<int>[1, 2, 3]));
      await expectLater(sink.close(), throwsException);

      verify(mockOutputStream.close()).called(1);
    });

    test('openWrite throws exception if OutputStream is null and nothing is written', () async {
      const uri = 'uri';
      final mockDocumentFile = MockDocumentFile();
      android.PigeonOverrides.documentFile_fromSingleUri = ({required String singleUri}) {
        return mockDocumentFile;
      };

      final mockContentResolver = MockContentResolver();
      when(mockContentResolver.openOutputStreamWithMode(uri, 'wt')).thenAnswer((_) async => null);
      when(mockContentResolver.openOutputStream(uri)).thenAnswer((_) async => null);
      android.PigeonOverrides.contentResolver_instance = mockContentResolver;

      final file = AndroidScopedStorageXFile(
        const PlatformScopedStorageXFileCreationParams(uri: uri),
      );

      final StreamSink<Uint8List> sink = file.openWrite(const PlatformOpenWriteParams());
      await expectLater(sink.close(), throwsA(isA<NullOutputStreamException>()));
    });

    test('openWrite closes OutputStream when flush throws', () async {
      const uri = 'uri';
      final mockDocumentFile = MockDocumentFile();
      android.PigeonOverrides.documentFile_fromSingleUri = ({required String singleUri}) {
        return mockDocumentFile;
      };

      final mockOutputStream = MockOutputStream();
      when(mockOutputStream.write(any)).thenAnswer((_) async {});
      when(mockOutputStream.flush()).thenThrow(Exception('Flush failed'));
      when(mockOutputStream.close()).thenAnswer((_) async {});
      final mockContentResolver = MockContentResolver();
      when(
        mockContentResolver.openOutputStreamWithMode(uri, 'wt'),
      ).thenAnswer((_) async => mockOutputStream);
      android.PigeonOverrides.contentResolver_instance = mockContentResolver;

      final file = AndroidScopedStorageXFile(
        const PlatformScopedStorageXFileCreationParams(uri: uri),
      );

      final StreamSink<Uint8List> sink = file.openWrite(const PlatformOpenWriteParams());
      sink.add(Uint8List.fromList(<int>[1, 2, 3]));
      await expectLater(sink.close(), throwsException);

      verify(mockOutputStream.close()).called(1);
    });

    test('openWrite closes OutputStream when addError is called', () async {
      const uri = 'uri';
      final mockDocumentFile = MockDocumentFile();
      android.PigeonOverrides.documentFile_fromSingleUri = ({required String singleUri}) {
        return mockDocumentFile;
      };

      final mockOutputStream = MockOutputStream();
      when(mockOutputStream.write(any)).thenAnswer((_) async {});
      when(mockOutputStream.flush()).thenAnswer((_) async {});
      when(mockOutputStream.close()).thenAnswer((_) async {});
      final mockContentResolver = MockContentResolver();
      when(
        mockContentResolver.openOutputStreamWithMode(uri, 'wt'),
      ).thenAnswer((_) async => mockOutputStream);
      android.PigeonOverrides.contentResolver_instance = mockContentResolver;

      final file = AndroidScopedStorageXFile(
        const PlatformScopedStorageXFileCreationParams(uri: uri),
      );

      final StreamSink<Uint8List> sink = file.openWrite(const PlatformOpenWriteParams());
      sink.add(Uint8List.fromList(<int>[1, 2, 3]));
      sink.addError(Exception('Upstream error'));
      await expectLater(sink.close(), throwsException);

      verify(mockOutputStream.close()).called(1);
    });
  });
}

void setUpInputStreamWithBytes(MockInputStream mockInputStream, Uint8List bytes) {
  Iterable<int> remainingBytes = bytes.toList();

  when(mockInputStream.skip(any)).thenAnswer((Invocation invocation) async {
    final amount = invocation.positionalArguments[0] as int;
    if (amount < 0) {
      return 0;
    }

    final Iterable<int> newRemainingBytes = remainingBytes.skip(amount);

    final int diff = remainingBytes.length - newRemainingBytes.length;
    remainingBytes = newRemainingBytes;
    return diff;
  });

  when(mockInputStream.readBytes(any)).thenAnswer((Invocation invocation) async {
    final len = invocation.positionalArguments[0] as int;

    final List<int> bytesRead = remainingBytes.take(len).toList();
    remainingBytes = remainingBytes.skip(len);

    return Uint8List.fromList(bytesRead);
  });

  when(mockInputStream.close()).thenAnswer((_) async {});
}

Uint8List combineLists(List<Uint8List> lists) {
  return Uint8List.fromList(lists.expand((Uint8List element) => element).toList());
}
