///|
test "ready message" {
  inspect(ready_message(), content="MoonBit v0.8 workspace is ready.")
}

///|
test "entry score range" {
  let score = entry_score(0.8, 0.2, 0.7, 0.9)
  inspect(score > 0.0 && score < 1.0, content="true")
}
