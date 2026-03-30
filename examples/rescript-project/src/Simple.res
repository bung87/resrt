// Simple test without Belt
let rec fib = (n) =>
  if (n <= 1) { n } else { fib(n - 1) + fib(n - 2) }

Js.log("Fibonacci test:")
Js.log2("fib(5):", fib(5))
Js.log2("fib(10):", fib(10))
Js.log2("fib(20):", fib(20))

// String concatenation
let greeting = "Hello"
let name = "ReScript"
let message = greeting ++ ", " ++ name ++ "!"
Js.log2("Message:", message)

// Pattern matching
type color = Red | Green | Blue
let c = Green
let colorName = switch c {
| Red => "Red"
| Green => "Green"
| Blue => "Blue"
}
Js.log2("Color:", colorName)

// Option type
let maybeValue = Some(42)
switch maybeValue {
| Some(v) => Js.log2("Got value:", v)
| None => Js.log("No value")
}

let noValue = None
switch noValue {
| Some(v) => Js.log2("Got value:", v)
| None => Js.log("No value (expected)")
}
