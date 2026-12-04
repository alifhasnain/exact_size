/// FEAT-025 tech section 5.2: CMP status plus the TCF signal give the PRD's [ConsentState].
library;

import '../domain/consent_state.dart';
import 'ads_platform.dart';
import 'tcf_reader.dart';

/// "Obtained" from UMP also covers "Do not consent", after which Google may serve limited ads
/// (T01 V4). FR-4 and CR-1 forbid that, so an answer without TCF purpose 1 is `refused`, and a
/// missing or unreadable signal under GDPR fails closed.
ConsentState mapConsent(CmpStatus status, TcfSignal? tcf) => switch (status) {
      CmpStatus.unknown => ConsentState.unknown,
      CmpStatus.notRequired => ConsentState.notRequired,
      CmpStatus.required => ConsentState.required,
      CmpStatus.obtained => purpose1Refused(tcf) ? ConsentState.refused : ConsentState.obtained,
    };

/// True when the signal is unreadable, or GDPR applies and purpose 1 is not granted.
bool purpose1Refused(TcfSignal? tcf) =>
    tcf == null || (tcf.gdprApplies == 1 && !(tcf.purposeConsents?.startsWith('1') ?? false));

/// The same mapping from the platform seam's two answers (status and [purpose1Refused]).
ConsentState consentFrom(CmpStatus status, {required bool purpose1Refused}) => status == CmpStatus.obtained
    ? (purpose1Refused ? ConsentState.refused : ConsentState.obtained)
    : mapConsent(status, null);
