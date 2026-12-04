/// [AdsPlatform] on `google_mobile_ads` and Google UMP (FEAT-025 ADR-008). With `ad_request.dart`,
/// the only file that imports the SDK. Every call is guarded and returns an enum (FR-29).
library;

import 'dart:async';

import 'package:flutter/foundation.dart' show kReleaseMode;
import 'package:google_mobile_ads/google_mobile_ads.dart';

import 'ad_request.dart';
import 'ads_platform.dart';
import 'consent_mapping.dart' as mapping;
import 'tcf_reader.dart';

/// Debug-only UMP settings (OQ-T4): `EXACTSIZE_UMP_GEO=eea|other` and the test-device hash that
/// UMP prints in logcat. Ignored in release builds; never written in docs.
const _debugGeo = String.fromEnvironment('EXACTSIZE_UMP_GEO');
const _debugDevice = String.fromEnvironment('EXACTSIZE_UMP_TEST_DEVICE');

class GmaAdsPlatform implements AdsPlatform {
  const GmaAdsPlatform([this._tcf = const AndroidTcfReader()]);

  final TcfReader _tcf;

  static ConsentRequestParameters _params() {
    if (kReleaseMode || _debugGeo.isEmpty) return ConsentRequestParameters();
    final geo = _debugGeo == 'eea' ? DebugGeography.debugGeographyEea : DebugGeography.debugGeographyOther;
    return ConsentRequestParameters(
      consentDebugSettings: ConsentDebugSettings(
        debugGeography: geo,
        testIdentifiers: _debugDevice.isEmpty ? null : [_debugDevice],
      ),
    );
  }

  @override
  Future<ConsentUpdate> refreshConsent() => guarded(() {
        final done = Completer<ConsentUpdate>();
        ConsentInformation.instance.requestConsentInfoUpdate(
          _params(),
          () => done.complete(ConsentUpdate.ok),
          (_) => done.complete(ConsentUpdate.failed),
        );
        return done.future;
      }, ConsentUpdate.failed);

  @override
  Future<CmpStatus> consentStatus() => guarded(() async {
        return switch (await ConsentInformation.instance.getConsentStatus()) {
          ConsentStatus.notRequired => CmpStatus.notRequired,
          ConsentStatus.obtained => CmpStatus.obtained,
          ConsentStatus.required => CmpStatus.required,
          ConsentStatus.unknown => CmpStatus.unknown,
        };
      }, CmpStatus.unknown);

  @override
  Future<bool> purpose1Refused() => guarded(() async => mapping.purpose1Refused(_tcf.read()), true);

  @override
  Future<FormResult> showConsentFormIfRequired() => guarded(() async {
        if (await consentStatus() != CmpStatus.required) return FormResult.notNeeded;
        final done = Completer<FormResult>();
        await ConsentForm.loadAndShowConsentFormIfRequired(
          (FormError? e) => done.complete(e == null ? FormResult.shown : FormResult.failed),
        );
        return done.future;
      }, FormResult.failed, timeout: null); // waits on the user's answer (CR-12: Back does not close it)

  @override
  Future<bool> privacyOptionsRequired() => guarded(
        () async =>
            await ConsentInformation.instance.getPrivacyOptionsRequirementStatus() == PrivacyOptionsRequirementStatus.required,
        false,
      );

  @override
  Future<FormResult> showPrivacyOptions() => guarded(() async {
        final done = Completer<FormResult>();
        await ConsentForm.showPrivacyOptionsForm(
          (FormError? e) => done.complete(e == null ? FormResult.shown : FormResult.failed),
        );
        return done.future;
      }, FormResult.failed, timeout: null); // waits on the user's answer

  @override
  Future<SdkInit> initialize() => guarded(() async {
        await MobileAds.instance.initialize();
        await MobileAds.instance.updateRequestConfiguration(audiencePolicy()); // FR-11, FR-12
        return SdkInit.ready;
      }, SdkInit.failed);
}
