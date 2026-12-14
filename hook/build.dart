import 'dart:io';

import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';
import 'package:logging/logging.dart';
import 'package:native_toolchain_cmake/native_toolchain_cmake.dart';

/// Builds `src/` with CMake for the target of the app: the C
/// interface and the engine linked into one shared library, bundled with
/// the app.
void main(List<String> args) async {
  await build(args, (input, output) async {
    if (!input.config.buildCodeAssets) return;
    final logger = Logger.detached('parakeet_ggml')
      ..level = Level.WARNING
      ..onRecord.listen((record) => stderr.writeln(record.message));
    final code = input.config.code;
    final install = input.outputDirectory.resolve('install/');
    await CMakeBuilder.create(
      name: 'parakeet_ggml',
      sourceDir: input.packageRoot.resolve('src/'),
      defines: {
        'CMAKE_BUILD_TYPE': 'Release',
        'CMAKE_INSTALL_PREFIX': install.toFilePath(),
        // Desktop PCs: the instructions of x86-64-v3 (2013 on), without
        // which ggml is several times slower. Phones keep the ARMv8 base.
        if (code.targetArchitecture == Architecture.x64) ...{
          'GGML_AVX': 'ON',
          'GGML_AVX2': 'ON',
          'GGML_FMA': 'ON',
          'GGML_F16C': 'ON',
          'GGML_BMI2': 'ON',
        },
      },
      targets: ['install'],
      parallelUseAllProcessors: true,
      logger: logger,
    ).run(input: input, output: output, logger: logger);

    final file = switch (code.targetOS) {
      OS.windows => 'install/lib/parakeet_ggml.dll',
      OS.macOS || OS.iOS => 'install/lib/libparakeet_ggml.dylib',
      _ => 'install/lib/libparakeet_ggml.so',
    };
    output.assets.code.add(
      CodeAsset(
        package: input.packageName,
        name: 'parakeet_ggml.dart',
        linkMode: DynamicLoadingBundled(),
        file: input.outputDirectory.resolve(file),
      ),
    );
    output.dependencies.add(input.packageRoot.resolve('src/'));
  });
}
