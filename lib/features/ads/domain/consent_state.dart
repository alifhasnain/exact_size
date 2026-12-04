/// Ad consent as ExactSize sees it (FEAT-025 FR-1, FR-4, FR-36; tech section 5.2).
/// No timestamp or identifier is kept with it.
library;

enum ConsentState {
  unknown,
  notRequired,
  required,
  obtained,

  /// The CMP reports an answer, but TCF purpose 1 (store/access) was not granted.
  refused;

  /// Only these two states let an ad be requested (FR-1).
  bool get allowsAds => this == obtained || this == notRequired;
}
