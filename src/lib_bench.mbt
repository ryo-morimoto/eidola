///|
test "entry_score benchmark" (b : @bench.T) {
  b.bench(() => ignore(entry_score(0.8, 0.2, 0.7, 0.9)))
}
