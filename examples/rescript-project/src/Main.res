// Main entry point - imports and runs all modules
// In ReScript, modules are automatically available

Js.log("=== ReScript Runtime Test Suite ===")
Js.log("")

// Test 1: Basic functions
Js.log("1. Testing basic functions:")
let msg = "Hello, " ++ "ReScript" ++ "!"
Js.log2("  ", msg)

// Test 2: Math
Js.log("")
Js.log("2. Testing math operations:")
let sum = 1 + 2 + 3 + 4 + 5
Js.log2("  Sum:", sum)

// Test 3: Arrays
Js.log("")
Js.log("3. Testing arrays:")
let arr = [1, 2, 3, 4, 5]
let mapped = Belt.Array.map(arr, x => x * 2)
Js.log2("  Original:", arr)
Js.log2("  Mapped (x*2):", mapped)

// Test 4: Records
Js.log("")
Js.log("4. Testing records:")
type point = { x: int, y: int }
let p = { x: 10, y: 20 }
Js.log2("  Point: (" ++ Belt.Int.toString(p.x) ++ ", " ++ Belt.Int.toString(p.y) ++ ")", "")

// Test 5: Pattern matching
Js.log("")
Js.log("5. Testing pattern matching:")
type color = Red | Green | Blue
let c = Green
let colorName = switch c {
| Red => "Red"
| Green => "Green"
| Blue => "Blue"
}
Js.log2("  Color:", colorName)

// Test 6: Options
Js.log("")
Js.log("6. Testing options:")
let maybeValue = Some(42)
switch maybeValue {
| Some(v) => Js.log2("  Got value:", v)
| None => Js.log("  No value")
}

// Test 7: Curried functions
Js.log("")
Js.log("7. Testing curried functions:")
let add = (a, b) => a + b
let add5 = add(5, _)
let result = add5(10)
Js.log2("  add5(10) =", result)

Js.log("")
Js.log("=== All tests completed! ===")
