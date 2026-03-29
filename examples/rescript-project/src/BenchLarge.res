// Larger benchmark
let start = Js.Date.now()

// More iterations
let arr = Belt.Array.makeBy(100000, i => i)
let sum = Belt.Array.reduce(arr, 0, (acc, x) => acc + x)
Js.log2("Sum of 0..99999:", sum)

let end = Js.Date.now()
Js.log2("Time (ms):", end -. start)
