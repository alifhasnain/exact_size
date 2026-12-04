/// FEAT-008-T03 (gate G1, FR-2, tech R3): SHA-256 of Fill render buffers,
/// recorded with the code before the `es_resample` stride change. Keys are
/// `host:<case>` and `api<N>-<abi>:<row>` (stb output may differ by CPU, so the
/// device key carries the ABI). Values are hashes only: no pixels, no geometry.
/// Update only for a deliberate Fill change, and say why in docs/CHANGELOG.md.
library;

/// Devices whose rows are recorded: a missing or different row fails there.
/// Any other device prints `FILL-SHA <key> <sha>` lines and passes.
const fillShaRecordedDevices = <String>{'api36-android_arm64', 'api28-android_x64'};

const fillShaBaseline = <String, String>{
  // Host (Windows x64 MSVC build of es_codec), 2026-12-04.
  'host:orient_1_exif.jpg:e1:r0:97x61': '3969d7f65de608861c7d4b70e3f533c39d490fbedb0927459e6e9ff682196f16',
  'host:orient_1_exif.jpg:e2:r0:97x61': '8f25db2aa5e5fafa0e650ba81619b49dcd430238e79f7c544884add7e7adf40d',
  'host:orient_1_exif.jpg:e3:r0:97x61': '6594a11016268c76ec95b3616c59ce535a48abe6dc988cc9108e24f7580338c2',
  'host:orient_1_exif.jpg:e4:r0:97x61': '9540e04d4af32fd0017c8a34fa820a6937ea99b194ad039fd7acb27f06518d94',
  'host:orient_1_exif.jpg:e5:r0:97x61': '25c299f345185476f569bcf0a172915b0e114fdbabb9637e159d84801f2b4b72',
  'host:orient_1_exif.jpg:e6:r0:97x61': 'bfd6d34c22d22d6c59aac41caa06f2964cb91a1dac22c32a17e234a83e9ad485',
  'host:orient_1_exif.jpg:e7:r0:97x61': '603959d13dddf8daf78e84f453959471e4c4faa56046025a606101233695be34',
  'host:orient_1_exif.jpg:e8:r0:97x61': '1b84165a31da2e4dd887d84b7320b50b1f359be6f92adfd9fac8560cb846d90c',
  'host:orient_1_exif.jpg:e1:r1:61x97': 'f18cfed341b0510e499a9ab6383cd61e1e6e6187116f04df299ed5a78b0e0bc9',
  'host:orient_1_exif.jpg:e6:r3:300x200': '1be267269f4bbbaefc156eaf92460ab585a1e5caba8207c62378e86206420acf',
  'host:orient_1_exif.jpg:e1:r0:1500x1000': '08241e973a5fd8ae93406ccee0889a705cffb7159eccedb480ac472880e2cd01',
  'host:alpha_partial.png:e1:r0:97x61': 'd3635f44d05d0bcfc9550ad66ffecb3496d57553e3f2d42631ed58e8a96e1c4b',
  'host:alpha_opaque.png:e1:r0:97x61': '797050ab6a48778c9d96a2f4a28cdd4d2edb2df5518c46c98a5d776c7fb5cf86',
  'host:chart_zone_plate.png:e1:r0:97x61': 'bfc770e61814cd0ef5310f1ee5f41982889ab1001f2ab934ae091e80635fc1e0',
  'host:chart_zone_plate.png:e1:r0:151x101': '570d5c2d422b12e4d63bfa4e53d554b8fde732c53af2cb5881e0f3d8244274eb',
  'host:chart_diagonal.png:e1:r0:150x100': 'ad28091c41a3e105e287f6604f865129e065a6a8bc46fe664c564c69cb1d7428',
  'host:chart_diagonal.png:e8:r2:33x47': '4b4f9fae4bb891020bdcd659b274092b3cd82e30590cf7a4e83a93c417693779',
  // Realme phone, Android 16 (API 36), arm64, 2026-12-04 (synthetic crop fixtures only).
  'api36-android_arm64:jpeg_exif1': '6994a9639f748163454f62562b6d3c28df7e858e8d294d5ad34cf997c5df95b0',
  'api36-android_arm64:jpeg_exif2': '8588a86170e116cf1a3449e7946677d4767694963f7f3e0a970e57015cba03f3',
  'api36-android_arm64:jpeg_exif3': '8588a86170e116cf1a3449e7946677d4767694963f7f3e0a970e57015cba03f3',
  'api36-android_arm64:jpeg_exif4': '6994a9639f748163454f62562b6d3c28df7e858e8d294d5ad34cf997c5df95b0',
  'api36-android_arm64:jpeg_exif5': '8015271d64f03d92f1869845b847e27939631a14b7c1401ad30272f366e88ea0',
  'api36-android_arm64:jpeg_exif6': '42972854364799ad850628300ea82b249f7e36516970bb22d83bc0688103dd7f',
  'api36-android_arm64:jpeg_exif7': 'c44182110a428a37e329d3ce1ccf808eb282b5fb6856802b04f83f3dce2b8254',
  'api36-android_arm64:jpeg_exif8': 'cadc328b6353ac7060c28db08e8278128d50e9b38959830c34b3338dfd81f623',
  'api36-android_arm64:heic_1': '754d0151adcfcd787743e0956468b2533a6f52caf761567f9ed27a1aa6b8f085',
  'api36-android_arm64:heic_exif6': '488a661b406ce7f43f56600cc9abd96a1dc703329e6497f6ab3d746e6fee2dcd',
  'api36-android_arm64:heic_irot7': '2022734f6b41226c8d8fac834c1420167ed498d72f993a576ef6758978d73886',
  'api36-android_arm64:jpeg_turn1': '55c9d4bcc3b62586647d46dc74ae3c31287d7db4f32ea098a3e21bff2738066e',
  'api36-android_arm64:jpeg_exif6_turn3': '88a23b444e2d54a5224603f48317e9da05e2d756ebec0ae4fc5837e3c96e7c54',
  'api36-android_arm64:jpeg_upscaled': 'f8ab80309e9a0bacbcc3f613f6fc2fba87aadf5c742d1e3489edb4a4059b64a1',
  'api36-android_arm64:png_alpha': 'd3635f44d05d0bcfc9550ad66ffecb3496d57553e3f2d42631ed58e8a96e1c4b',
  'api36-android_arm64:png_opaque': '797050ab6a48778c9d96a2f4a28cdd4d2edb2df5518c46c98a5d776c7fb5cf86',
  'api36-android_arm64:png_zone': '570d5c2d422b12e4d63bfa4e53d554b8fde732c53af2cb5881e0f3d8244274eb',
  'api36-android_arm64:png_diagonal': '5ee4fd12c56b89a956dd2fc56fa828bcfbd81cc8d8c8278309d49585fd2751d7',
  'api36-android_arm64:png_diagonal_turn2': '71e55671cf3b48d051bf0178791b93b1fbabf8cc2905900f9d12587f0eb4ea86',
  // CI API 28 x86_64 emulator, P1 run 47302799827, 2026-12-04.
  'api28-android_x64:jpeg_exif1': '6994a9639f748163454f62562b6d3c28df7e858e8d294d5ad34cf997c5df95b0',
  'api28-android_x64:jpeg_exif2': '8588a86170e116cf1a3449e7946677d4767694963f7f3e0a970e57015cba03f3',
  'api28-android_x64:jpeg_exif3': '8588a86170e116cf1a3449e7946677d4767694963f7f3e0a970e57015cba03f3',
  'api28-android_x64:jpeg_exif4': '6994a9639f748163454f62562b6d3c28df7e858e8d294d5ad34cf997c5df95b0',
  'api28-android_x64:jpeg_exif5': '8015271d64f03d92f1869845b847e27939631a14b7c1401ad30272f366e88ea0',
  'api28-android_x64:jpeg_exif6': '42972854364799ad850628300ea82b249f7e36516970bb22d83bc0688103dd7f',
  'api28-android_x64:jpeg_exif7': 'c44182110a428a37e329d3ce1ccf808eb282b5fb6856802b04f83f3dce2b8254',
  'api28-android_x64:jpeg_exif8': 'cadc328b6353ac7060c28db08e8278128d50e9b38959830c34b3338dfd81f623',
  'api28-android_x64:heic_1': '989806a79556b91734bccce402520ddf1ae5896cd06487c6af9c9bab2e500aed',
  'api28-android_x64:heic_exif6': 'ff8fda816f3e97736ee354f920478c91ee81685e1709f143fa5c5d30779d648b',
  'api28-android_x64:heic_irot7': '4dc8c47a6dacb5afa52e5096628b3bb04d988b7f727ab5edc0558502a25ffb37',
  'api28-android_x64:jpeg_turn1': '55c9d4bcc3b62586647d46dc74ae3c31287d7db4f32ea098a3e21bff2738066e',
  'api28-android_x64:jpeg_exif6_turn3': '88a23b444e2d54a5224603f48317e9da05e2d756ebec0ae4fc5837e3c96e7c54',
  'api28-android_x64:jpeg_upscaled': 'f8ab80309e9a0bacbcc3f613f6fc2fba87aadf5c742d1e3489edb4a4059b64a1',
  'api28-android_x64:png_alpha': 'd3635f44d05d0bcfc9550ad66ffecb3496d57553e3f2d42631ed58e8a96e1c4b',
  'api28-android_x64:png_opaque': '797050ab6a48778c9d96a2f4a28cdd4d2edb2df5518c46c98a5d776c7fb5cf86',
  'api28-android_x64:png_zone': '570d5c2d422b12e4d63bfa4e53d554b8fde732c53af2cb5881e0f3d8244274eb',
  'api28-android_x64:png_diagonal': '5ee4fd12c56b89a956dd2fc56fa828bcfbd81cc8d8c8278309d49585fd2751d7',
  'api28-android_x64:png_diagonal_turn2': '71e55671cf3b48d051bf0178791b93b1fbabf8cc2905900f9d12587f0eb4ea86',
};

/// Keys of [actual] whose hash is missing from or differs in [baseline].
List<String> fillShaMismatches(Map<String, String> actual, Map<String, String> baseline) =>
    [for (final e in actual.entries) if (baseline[e.key] != e.value) e.key];

/// [baseline] with one hex digit of [key] changed: the planted-change check.
Map<String, String> fillShaPlanted(Map<String, String> baseline, String key) {
  final v = baseline[key]!;
  return {...baseline, key: '${v.substring(0, v.length - 1)}${v.endsWith('0') ? '1' : '0'}'};
}
