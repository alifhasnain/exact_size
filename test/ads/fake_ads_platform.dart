import 'package:exact_size/features/ads/data/ads_platform.dart';

/// Scripted [AdsPlatform] for controller and slot tests. Records every call by name.
class FakeAdsPlatform implements AdsPlatform {
  FakeAdsPlatform({
    this.update = ConsentUpdate.ok,
    this.status = CmpStatus.notRequired,
    this.refused = false,
    this.form = FormResult.notNeeded,
    this.optionsRequired = false,
    this.options = FormResult.shown,
    this.init = SdkInit.ready,
  });

  ConsentUpdate update;
  CmpStatus status;
  bool refused;
  FormResult form;
  bool optionsRequired;
  FormResult options;
  SdkInit init;
  final calls = <String>[];

  @override
  Future<ConsentUpdate> refreshConsent() async => _call('refreshConsent', update);

  @override
  Future<CmpStatus> consentStatus() async => _call('consentStatus', status);

  @override
  Future<bool> purpose1Refused() async => _call('purpose1Refused', refused);

  @override
  Future<FormResult> showConsentFormIfRequired() async => _call('showConsentFormIfRequired', form);

  @override
  Future<bool> privacyOptionsRequired() async => _call('privacyOptionsRequired', optionsRequired);

  @override
  Future<FormResult> showPrivacyOptions() async => _call('showPrivacyOptions', options);

  @override
  Future<SdkInit> initialize() async => _call('initialize', init);

  T _call<T>(String name, T value) {
    calls.add(name);
    return value;
  }
}
