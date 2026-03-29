// Simple benchmark
let start = Js.Date.now()

// Array operations benchmark
let arr = Belt.Array.makeBy(10000, i => i)
let sum = Belt.Array.reduce(arr, 0, (acc, x) => acc + x)
Js.log2("Sum of 0..9999:", sum)

// Function call benchmark  
let rec fib = (n) =>
  if (n <= 1) { n } else { fib(n - 1) + fib(n - 2) }

Js.log2("fib(20):", fib(20))

let end = Js.Date.now()
Js.log2("Time (ms):", end -. start)
