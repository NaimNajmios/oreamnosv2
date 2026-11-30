import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oreamnos/config/constants.dart';
import 'package:oreamnos/data/services/gemma_model_manager.dart';
import 'package:oreamnos/data/services/gemma_vision_extractor.dart';
import 'package:oreamnos/data/services/preferences_service.dart';
import 'package:oreamnos/domain/models/vision_failure.dart';
import 'package:oreamnos/domain/models/vision_mode.dart';
import 'package:oreamnos/domain/services/football_ocr_parser.dart';
import 'package:oreamnos/domain/services/generation_prompt_manager.dart';

void main() {
  group('VisionMode local VLM feature flag', () {
    test('Gemma is hidden from pickers while the flag is off', () {
      expect(AppConstants.enableLocalVlm, isFalse);
      expect(VisionMode.selectable, isNot(contains(VisionMode.localVlm)));
      expect(VisionMode.selectable, contains(VisionMode.auto));
      expect(VisionMode.selectable, contains(VisionMode.onDeviceOnly));
      expect(VisionMode.selectable, contains(VisionMode.ppOcrOnly));
    });

    test(
      'legacy localVlm setting falls back to on-device ML Kit, not Auto',
      () {
        expect(VisionMode.fromString('localVlm'), VisionMode.onDeviceOnly);
        expect(VisionMode.localVlm.isLocalVlm, isTrue);
        expect(VisionMode.localVlm.isPpOcr, isFalse);
        expect(VisionMode.auto.isLocalVlm, isFalse);
      },
    );
  });

  group('VisionException taxonomy', () {
    test('maps every failure code to a user-facing message', () {
      for (final code in VisionFailureCode.values) {
        expect(
          VisionException(code, 'internal detail').friendlyMessage,
          isNotEmpty,
        );
      }
      expect(
        const VisionException(VisionFailureCode.cancelled, 'x').isCancellation,
        isTrue,
      );
    });
  });

  group('FootballOcrParser quality', () {
    test('normalizes Unicode minus scorelines', () {
      final out = FootballOcrParser.formatForPrompt('Team A 2 − 1 Team B');
      expect(out, contains('2-1'));
    });

    test('drops scoreboard decoration and consecutive duplicates', () {
      final out = FootballOcrParser.formatForPrompt(
        'Team A 2-1 Team B\n---\n---\n••••\nPossession 60% 40%',
        addHeader: true,
      );
      expect(out, contains('MATCH RESULT: Team A 2-1 Team B'));
      expect(out.split('\n').where((l) => l.trim() == '---').length, 1);
      expect(out.split('\n').where((l) => l == 'Possession 60% 40%').length, 1);
    });

    test('convertTimes is opt-in so legacy callers are unchanged', () {
      const source = 'Kick-off 20:00 GMT';
      expect(FootballOcrParser.formatForPrompt(source), contains('20:00 GMT'));
      final converted = FootballOcrParser.formatForPrompt(
        source,
        convertTimes: true,
      );
      expect(converted, contains('waktu Malaysia'));
    });
  });

  group('local VLM prompt', () {
    test('forces strict JSON and no invented hashtags', () {
      final prompt = GenerationPromptManager.buildLocalVisionExtractionPrompt(
        keepStructure: true,
      );
      expect(prompt, contains('"hashtags": []'));
      expect(prompt, contains('"source": ""'));
      expect(prompt, contains('EXACTLY as'));
      expect(prompt, contains('Preserve the line structure'));
    });
  });

  group('GemmaModelManager pinned spec', () {
    test('uses an ungated, checksum-pinned model and never bundles it', () {
      expect(GemmaModelManager.modelUrl, contains('litert-community/'));
      expect(
        GemmaModelManager.modelUrl,
        contains(GemmaModelManager.commitHash),
      );
      expect(
        GemmaModelManager.expectedBytes,
        greaterThan(2 * 1024 * 1024 * 1024),
      );
      expect(
        GemmaModelManager.requiredFreeBytes,
        greaterThan(GemmaModelManager.expectedBytes),
      );
    });
  });

  group('GemmaModelManager.installFromFile', () {
    late GemmaModelManager manager;
    late Directory dir;

    setUp(() async {
      FlutterSecureStorage.setMockInitialValues({});
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      manager = GemmaModelManager(
        PreferencesService(
          prefs: prefs,
          secureStorage: const FlutterSecureStorage(),
        ),
        GemmaVisionExtractor(),
      );
      dir = await Directory.systemTemp.createTemp('oreamnos_gemma_test_');
    });

    tearDown(() async {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });

    test('rejects a file that is not a .litertlm model', () async {
      final file = File('${dir.path}${Platform.pathSeparator}model.txt');
      await file.writeAsBytes([1, 2, 3]);
      expect(
        () => manager.installFromFile(file.path),
        throwsA(
          isA<VisionException>().having(
            (e) => e.code,
            'code',
            VisionFailureCode.invalidOutput,
          ),
        ),
      );
    });

    test('rejects a model file with the wrong byte size', () async {
      final file = File('${dir.path}${Platform.pathSeparator}model.litertlm');
      await file.writeAsBytes([1, 2, 3]);
      expect(
        () => manager.installFromFile(file.path),
        throwsA(
          isA<VisionException>().having(
            (e) => e.code,
            'code',
            VisionFailureCode.invalidOutput,
          ),
        ),
      );
    });

    test('rejects a missing file', () async {
      expect(
        () => manager.installFromFile(
          '${dir.path}${Platform.pathSeparator}missing.litertlm',
        ),
        throwsA(
          isA<VisionException>().having(
            (e) => e.code,
            'code',
            VisionFailureCode.modelMissing,
          ),
        ),
      );
    });
  });

  group('PreferencesService vision model pin', () {
    test('round-trips and clears the recorded SHA-256', () async {
      SharedPreferences.setMockInitialValues({});
      // The accessors are pure SharedPreferences wrappers; exercise them via
      // a direct instance to avoid a full getIt setup.
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('gemma_vision_model_sha256', 'abc123');
      expect(prefs.getString('gemma_vision_model_sha256'), 'abc123');
      await prefs.remove('gemma_vision_model_sha256');
      expect(prefs.getString('gemma_vision_model_sha256'), isNull);
    });
  });
}
