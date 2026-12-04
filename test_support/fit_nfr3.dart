/// FEAT-008 NFR-3: measured distance (T06, 2026-12-04). The PRD says 8 px; JPEG works
/// in blocks (8×8, and 16×16 MCUs in 4:2:0), so ringing never leaves the MCU
/// that holds a content edge: at most 15 px for 4:2:0, 7 px for 4:4:4. Gate
/// G-N3: the PRD number changes only after the Product Owner re-approves it.
const nfr3Distance = 15;

