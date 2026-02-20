///|
/// Message used to verify the local MoonBit setup.
pub fn ready_message() -> String {
  "MoonBit v0.8 workspace is ready."
}

///|
/// Phase 0 score function described in README.
pub fn entry_score(
  similarity : Double,
  current_load : Double,
  success_rate : Double,
  cost_ratio : Double,
) -> Double {
  0.5 * similarity +
  0.2 * (1.0 - current_load) +
  0.2 * success_rate +
  0.1 * cost_ratio
}
