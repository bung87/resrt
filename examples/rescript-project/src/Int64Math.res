// Test Int64 operations
let a = Int64.of_int(100)
let b = Int64.of_int(50)

let sum = Int64.add(a, b)
let diff = Int64.sub(a, b)
let prod = Int64.mul(a, b)
let quot = Int64.div(a, b)

Js.log2("Sum:", sum)
Js.log2("Diff:", diff)
Js.log2("Prod:", prod)
Js.log2("Quot:", quot)
